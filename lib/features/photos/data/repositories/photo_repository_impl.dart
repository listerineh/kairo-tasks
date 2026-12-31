import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/network_info.dart';
import '../../../../core/services/logger_service.dart';
import '../../../../core/session/current_user.dart';
import '../../domain/entities/task_photo.dart';
import '../../domain/repositories/photo_repository.dart';
import '../datasources/photo_files.dart';
import '../datasources/photo_local_store.dart';
import '../datasources/photo_remote_datasource.dart';
import '../models/task_photo_model.dart';

/// Offline-first task photos. A photo is written to the device and to the
/// cache at once, then uploaded in order: files first, then the row. A
/// row whose task is not on the server yet (`23503`) stays queued and is
/// retried; one for someone else's task (`KP001`) is dropped.
@LazySingleton(as: PhotoRepository)
class PhotoRepositoryImpl implements PhotoRepository {
  PhotoRepositoryImpl(
    this._remote,
    this._local,
    this._files,
    this._network,
    this._user, {
    @ignoreParam DateTime Function()? clock,
    @ignoreParam String Function()? newId,
    @ignoreParam this._retryAfter = const Duration(seconds: 20),
  }) : _now = clock ?? DateTime.now,
       _newId = newId ?? const Uuid().v4;

  final PhotoRemoteDataSource _remote;
  final PhotoLocalStore _local;
  final PhotoFiles _files;
  final NetworkInfo _network;
  final CurrentUser _user;
  final DateTime Function() _now;
  final String Function() _newId;
  final Duration _retryAfter;

  static const _signedOut = AuthFailure(message: 'Not signed in');
  static const _replacesKey = '_replaces';

  final _events = StreamController<bool>.broadcast();
  // Lives as long as the repository (a singleton).
  // ignore: cancel_subscriptions
  StreamSubscription<bool>? _connectivity;
  Future<void> _lock = Future.value();
  Future<void> _syncing = Future.value();
  Timer? _retry;
  final _urls = <String, ({String url, DateTime until})>{};

  Future<T> _locked<T>(Future<T> Function() body) {
    final result = _lock.then((_) => body());
    _lock = result.then((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  Stream<Map<String, TaskPhoto>> watchPhotos() {
    final subscriptions = <StreamSubscription<Object?>>[];
    late final StreamController<Map<String, TaskPhoto>> out;

    out = StreamController<Map<String, TaskPhoto>>(
      onListen: () {
        final userId = _user.id;
        if (userId == null) {
          out
            ..addError(_signedOut)
            ..close();
          return;
        }
        _connectivity ??= _network.onConnectionChanged.listen((online) {
          if (online) _kickSync();
        }, onError: (Object _) {});

        Future<void> emitStored() async {
          final rows = await _local.readRows(userId);
          if (out.isClosed) return;
          out.add(_byTask(rows ?? const []));
        }

        Future<void> refresh() async {
          try {
            final server = await _remote.fetchPhotos();
            final rows = await _locked(() async {
              final merged = _merge(
                server,
                await _local.readRows(userId) ?? const [],
                await _local.readOutbox(userId),
              );
              await _local.writeRows(userId, merged);
              return merged;
            });
            if (!out.isClosed) out.add(_byTask(rows));
          } on NetworkException catch (e) {
            _log('photos.refresh', e.message);
          } on ServerException catch (e) {
            _log('photos.refresh', e.message);
          }
        }

        unawaited(() async {
          await emitStored();
          await refresh();
          _kickSync();
        }());

        subscriptions
          ..add(
            _remote.changes().listen(
              (_) => unawaited(refresh()),
              onError: (Object _) {},
            ),
          )
          ..add(
            _events.stream.listen(
              (local) => unawaited(local ? emitStored() : refresh()),
            ),
          );
      },
      onCancel: () async {
        for (final s in subscriptions) {
          await s.cancel();
        }
        unawaited(out.close());
      },
    );
    return out.stream;
  }

  /// Server rows, keeping this device's file paths, with queued changes
  /// on top: a pending upload wins over the server, a pending delete hides
  /// the photo.
  static List<Map<String, dynamic>> _merge(
    List<Map<String, dynamic>> server,
    List<Map<String, dynamic>> stored,
    List<PhotoOp> ops,
  ) {
    final storedById = {for (final r in stored) r['id']: r};
    final byTask = <String, Map<String, dynamic>>{
      for (final r in server)
        r['task_id'] as String: {
          ...r,
          if (storedById[r['id']] case final mine?) ...{
            TaskPhotoModel.localKey: mine[TaskPhotoModel.localKey],
            TaskPhotoModel.localThumbKey: mine[TaskPhotoModel.localThumbKey],
          },
        },
    };
    for (final op in ops) {
      switch (op.kind) {
        case PhotoOpKind.upload:
          byTask[op.taskId] = Map.of(op.changes)..remove(_replacesKey);
        case PhotoOpKind.delete:
          byTask.remove(op.taskId);
      }
    }
    return byTask.values.toList();
  }

  static Map<String, TaskPhoto> _byTask(List<Map<String, dynamic>> rows) => {
    for (final r in rows) r['task_id'] as String: TaskPhotoModel.fromJson(r),
  };

  @override
  Future<Either<Failure, TaskPhoto>> attach(
    String taskId,
    ProcessedPhoto photo,
  ) async {
    final userId = _user.id;
    if (userId == null) return const Left(_signedOut);
    final id = _newId();
    final local = await _files.write(id, photo.full);
    final localThumb = await _files.write('${id}_thumb', photo.thumb);
    final row = <String, dynamic>{
      'id': id,
      'task_id': taskId,
      'owner_id': userId,
      'path': TaskPhotoModel.pathFor(userId, taskId, id),
      'thumb_path': TaskPhotoModel.thumbPathFor(userId, taskId, id),
      'width': photo.width,
      'height': photo.height,
      'taken_at': _now().toUtc().toIso8601String(),
      TaskPhotoModel.localKey: local,
      TaskPhotoModel.localThumbKey: localThumb,
    };
    await _locked(() async {
      final earlier = _rowFor(await _local.readRows(userId), taskId);
      final ops = await _local.readOutbox(userId);
      // An earlier upload still waiting is replaced; its files go too.
      final waiting = ops.where(
        (o) => o.taskId == taskId && o.kind == PhotoOpKind.upload,
      );
      final replaces = <String>[
        if (earlier != null) ...[
          earlier['path'] as String,
          earlier['thumb_path'] as String,
        ],
        for (final o in waiting)
          for (final p in (o.changes[_replacesKey] as List?) ?? const [])
            p as String,
      ];
      if (earlier != null) {
        await _files.delete(earlier[TaskPhotoModel.localKey] as String?);
        await _files.delete(earlier[TaskPhotoModel.localThumbKey] as String?);
      }
      await _local.putRow(userId, row);
      await _local.writeOutbox(userId, [
        for (final o in ops)
          if (!(o.taskId == taskId && o.kind == PhotoOpKind.upload)) o,
        PhotoOp(
          kind: PhotoOpKind.upload,
          taskId: taskId,
          at: _now(),
          changes: {...row, _replacesKey: replaces.toSet().toList()},
        ),
      ]);
    });
    _events.add(true);
    _kickSync();
    return Right(TaskPhotoModel.fromJson(row));
  }

  @override
  Future<void> forgetLocal(String userId) => _locked(() async {
    _retry?.cancel();
    _retry = null;
    _urls.clear();
    final rows = await _local.readRows(userId) ?? const [];
    final ops = await _local.readOutbox(userId);
    for (final changes in [...rows, for (final o in ops) o.changes]) {
      await _files.delete(changes[TaskPhotoModel.localKey] as String?);
      await _files.delete(changes[TaskPhotoModel.localThumbKey] as String?);
    }
    await _local.writeRows(userId, const []);
    await _local.writeOutbox(userId, const []);
  });

  @override
  Future<Either<Failure, Unit>> remove(String taskId) async {
    final userId = _user.id;
    if (userId == null) return const Left(_signedOut);
    await _locked(() async {
      final row = _rowFor(await _local.readRows(userId), taskId);
      final ops = await _local.readOutbox(userId);
      final paths = <String>{
        if (row != null) ...[
          row['path'] as String,
          row['thumb_path'] as String,
        ],
        for (final o in ops)
          if (o.taskId == taskId && o.kind == PhotoOpKind.upload)
            for (final p in (o.changes[_replacesKey] as List?) ?? const [])
              p as String,
      };
      if (row != null) {
        await _files.delete(row[TaskPhotoModel.localKey] as String?);
        await _files.delete(row[TaskPhotoModel.localThumbKey] as String?);
      }
      await _local.removeRow(userId, taskId);
      await _local.writeOutbox(userId, [
        for (final o in ops)
          if (o.taskId != taskId) o,
        PhotoOp(
          kind: PhotoOpKind.delete,
          taskId: taskId,
          at: _now(),
          changes: {'paths': paths.toList()},
        ),
      ]);
    });
    _events.add(true);
    _kickSync();
    return const Right(unit);
  }

  /// Signed for an hour; reused for 50 minutes.
  void _keepUrl(String path, String url) =>
      _urls[path] = (url: url, until: _now().add(const Duration(minutes: 50)));

  @override
  Future<void> prepareSources(List<String> paths) async {
    final missing = [
      for (final p in paths.toSet())
        if (!(_urls[p]?.until.isAfter(_now()) ?? false)) p,
    ];
    if (missing.isEmpty) return;
    try {
      (await _remote.signedUrls(missing)).forEach(_keepUrl);
    } on NetworkException {
      // Each photo asks for its own link when it is shown.
    } on ServerException catch (e) {
      _log('photos.urls', e.message);
    }
  }

  @override
  Future<PhotoSource?> source(TaskPhoto photo, {required bool thumb}) async {
    final local = thumb ? photo.localThumbPath : photo.localPath;
    if (local != null && await _files.exists(local)) {
      return LocalPhotoSource(local);
    }
    final path = thumb ? photo.thumbPath : photo.path;
    final cached = _urls[path];
    if (cached != null && cached.until.isAfter(_now())) {
      return RemotePhotoSource(cached.url, cacheKey: path);
    }
    try {
      final url = await _remote.signedUrl(path);
      _keepUrl(path, url);
      return RemotePhotoSource(url, cacheKey: path);
    } on NetworkException {
      final seen = await _files.seen(path);
      return seen == null ? null : LocalPhotoSource(seen);
    } on ServerException catch (e) {
      _log('photos.url', e.message);
      return null;
    }
  }

  static Map<String, dynamic>? _rowFor(
    List<Map<String, dynamic>>? rows,
    String taskId,
  ) {
    for (final r in rows ?? const <Map<String, dynamic>>[]) {
      if (r['task_id'] == taskId) return r;
    }
    return null;
  }

  void _kickSync() {
    final userId = _user.id;
    if (userId == null) return;
    _syncing = _syncing.then((_) => _sync(userId)).catchError((Object e) {
      _log('photos.sync', '$e');
    });
  }

  Future<void> _sync(String userId) async {
    var sent = 0;
    try {
      while (true) {
        final op = await _locked(() async {
          final ops = await _local.readOutbox(userId);
          return ops.isEmpty ? null : ops.first;
        });
        if (op == null) break;
        try {
          await _send(op);
        } on ServerException catch (e) {
          if (e.code == '23503') {
            // The task is still on its way: try again a little later.
            _retry?.cancel();
            _retry = Timer(_retryAfter, _kickSync);
            break;
          }
          _log(
            e.code == 'KP001' ? 'photos.sync.dropped' : 'photos.sync.rejected',
            '${op.kind.name} ${op.taskId}: ${e.message}',
          );
        }
        await _locked(() async {
          final ops = await _local.readOutbox(userId);
          final rest = ops.isNotEmpty && ops.first == op ? ops.sublist(1) : ops;
          await _local.writeOutbox(userId, rest);
        });
        sent++;
      }
    } on NetworkException {
      return;
    }
    if (sent > 0) _events.add(false);
  }

  Future<void> _send(PhotoOp op) async {
    switch (op.kind) {
      case PhotoOpKind.upload:
        final row = op.changes;
        final full = await _files.read(row[TaskPhotoModel.localKey] as String);
        final thumb = await _files.read(
          row[TaskPhotoModel.localThumbKey] as String,
        );
        if (full == null || thumb == null) {
          _log('photos.sync.missingFile', op.taskId);
          return;
        }
        await _remote.uploadFile(row['path'] as String, full);
        await _remote.uploadFile(row['thumb_path'] as String, thumb);
        await _remote.upsertPhoto(TaskPhotoModel.serverColumns(row));
        final replaces = [
          for (final p in (row[_replacesKey] as List?) ?? const []) p as String,
        ];
        if (replaces.isNotEmpty) await _remote.removeFiles(replaces);
      case PhotoOpKind.delete:
        await _remote.deletePhoto(op.taskId);
        final paths = [
          for (final p in (op.changes['paths'] as List?) ?? const [])
            p as String,
        ];
        if (paths.isNotEmpty) await _remote.removeFiles(paths);
    }
  }

  static void _log(String operation, String detail) => LoggerService.instance
      .warning('Photo sync', data: {'operation': operation, 'detail': detail});
}
