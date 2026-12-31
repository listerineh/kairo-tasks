import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/network_info.dart';
import '../../../../core/services/logger_service.dart';
import '../../../../core/session/current_user.dart';
import '../../../tasks/data/sync/outbox.dart';
import '../../../tasks/data/sync/pending_op.dart';
import '../../domain/entities/goal.dart';
import '../../domain/repositories/goal_repository.dart';
import '../datasources/goal_local_store.dart';
import '../datasources/goal_remote_datasource.dart';
import '../models/goal_model.dart';

/// Offline-first goals, with the task outbox's rules ([enqueue], [overlay],
/// [updateStillWins]): the stored copy shows at once, changes are queued
/// and shown right away, then sent in order when online.
@LazySingleton(as: GoalRepository)
class GoalRepositoryImpl implements GoalRepository {
  GoalRepositoryImpl(
    this._remote,
    this._local,
    this._network,
    this._user, {
    @ignoreParam DateTime Function()? clock,
    @ignoreParam String Function()? newId,
  }) : _now = clock ?? DateTime.now,
       _newId = newId ?? const Uuid().v4;

  final GoalRemoteDataSource _remote;
  final GoalLocalStore _local;
  final NetworkInfo _network;
  final CurrentUser _user;
  final DateTime Function() _now;
  final String Function() _newId;

  static const _signedOut = AuthFailure(message: 'Not signed in');
  static const _localOnly = {'created_at', 'updated_at'};

  final _events = StreamController<bool>.broadcast();
  // Lives as long as the repository (a singleton).
  // ignore: cancel_subscriptions
  StreamSubscription<bool>? _connectivity;
  Future<void> _lock = Future.value();
  Future<void> _syncing = Future.value();
  String? _inFlight;

  Future<T> _locked<T>(Future<T> Function() body) {
    final result = _lock.then((_) => body());
    _lock = result.then((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  Stream<List<Goal>> watchGoals() {
    final subscriptions = <StreamSubscription<Object?>>[];
    late final StreamController<List<Goal>> out;
    var showed = false;

    out = StreamController<List<Goal>>(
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
          final ops = await _local.readOutbox(userId);
          if ((rows == null && ops.isEmpty) || out.isClosed) return;
          showed = true;
          out.add(_goals(overlay(rows ?? const [], ops)));
        }

        Future<void> refresh() async {
          try {
            final rows = await _remote.fetchGoals();
            await _local.writeRows(userId, rows);
            final ops = await _local.readOutbox(userId);
            if (out.isClosed) return;
            showed = true;
            out.add(_goals(overlay(rows, ops)));
          } on NetworkException catch (e) {
            if (!showed && !out.isClosed) {
              // Nothing stored and offline: an empty list, not an error, so
              // the app works without goals.
              showed = true;
              out.add(const []);
              _log('goals.refresh', e.message);
            }
          } on ServerException catch (e) {
            _log('goals.refresh', e.message);
            if (!showed && !out.isClosed) {
              showed = true;
              out.add(const []);
            }
          }
        }

        unawaited(() async {
          await emitStored();
          await refresh();
          _kickSync();
        }());

        subscriptions
          ..add(
            _remote
                .changes(userId)
                .listen((_) => unawaited(refresh()), onError: (Object _) {}),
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

  List<Goal> _goals(List<Map<String, dynamic>> rows) => [
    for (final row in rows) GoalModel.fromJson(row),
  ];

  @override
  Future<Either<Failure, Goal>> createGoal(GoalDraft draft) async {
    final userId = _user.id;
    if (userId == null) return const Left(_signedOut);
    final id = _newId();
    final now = _now();
    final row = {
      ...GoalModel.insertJson(draft, userId),
      'id': id,
      'created_at': GoalModel.time(now),
      'updated_at': GoalModel.time(now),
    };
    await _queue(
      userId,
      PendingOp(kind: PendingKind.create, taskId: id, at: now, changes: row),
    );
    return Right(GoalModel.fromJson(row));
  }

  @override
  Future<Either<Failure, Unit>> updateGoal(String id, GoalDraft draft) =>
      _write(id, GoalModel.updateJson(draft));

  @override
  Future<Either<Failure, Unit>> setCompletedAt(String id, DateTime? at) =>
      _write(id, {
        'completed_at': at == null ? null : GoalModel.time(at),
        'completed_day': at == null ? null : GoalModel.day(at.toLocal()),
      });

  @override
  Future<Either<Failure, Unit>> setArchived(
    String id, {
    required bool archived,
  }) => _write(id, {'archived_at': archived ? GoalModel.time(_now()) : null});

  @override
  Future<Either<Failure, Unit>> deleteGoal(String id) async {
    final userId = _user.id;
    if (userId == null) return const Left(_signedOut);
    await _queue(
      userId,
      PendingOp(kind: PendingKind.delete, taskId: id, at: _now()),
    );
    return const Right(unit);
  }

  Future<Either<Failure, Unit>> _write(
    String id,
    Map<String, dynamic> changes,
  ) async {
    final userId = _user.id;
    if (userId == null) return const Left(_signedOut);
    final now = _now();
    await _queue(
      userId,
      PendingOp(
        kind: PendingKind.update,
        taskId: id,
        at: now,
        changes: {...changes, 'updated_at': GoalModel.time(now)},
      ),
    );
    return const Right(unit);
  }

  Future<void> _queue(String userId, PendingOp op) async {
    await _locked(() async {
      final ops = enqueue(
        await _local.readOutbox(userId),
        op,
        firstInFlight: _inFlight == op.taskId,
      );
      await _local.writeOutbox(userId, ops);
    });
    _events.add(true);
    _kickSync();
  }

  /// Sends waiting goal changes now; the task repository calls it before
  /// sending a task that joins a goal created offline.
  Future<void> flush() {
    _kickSync();
    return _syncing;
  }

  void _kickSync() {
    final userId = _user.id;
    if (userId == null) return;
    _syncing = _syncing.then((_) => _sync(userId)).catchError((Object e) {
      _log('goals.sync', '$e');
    });
  }

  Future<void> _sync(String userId) async {
    var sent = 0;
    Map<String, Map<String, dynamic>>? server;
    try {
      while (true) {
        final op = await _locked(() async {
          final ops = await _local.readOutbox(userId);
          final first = ops.isEmpty ? null : ops.first;
          _inFlight = first?.taskId;
          return first;
        });
        if (op == null) break;
        if (op.kind == PendingKind.update && server == null) {
          server = {
            for (final r in await _remote.fetchGoals()) r['id'] as String: r,
          };
        }
        try {
          await _send(op, server);
        } on ServerException catch (e) {
          _log(
            'goals.sync.rejected',
            '${op.kind.name} ${op.taskId}: '
                '${e.message}',
          );
        }
        await _locked(() async {
          final ops = await _local.readOutbox(userId);
          final rest = ops.isNotEmpty && ops.first == op ? ops.sublist(1) : ops;
          await _local.writeOutbox(userId, rest);
          _inFlight = null;
        });
        sent++;
      }
    } on NetworkException {
      _inFlight = null;
      return;
    }
    if (sent > 0) _events.add(false);
  }

  Future<void> _send(
    PendingOp op,
    Map<String, Map<String, dynamic>>? server,
  ) async {
    switch (op.kind) {
      case PendingKind.create:
        final row = _serverColumns(op.changes)..['id'] = op.taskId;
        try {
          await _remote.insertGoal(row);
        } on ServerException catch (e) {
          if (e.code != '23505') rethrow;
          await _remote.updateGoal(
            op.taskId,
            _serverColumns(op.changes)
              ..remove('id')
              ..remove('owner_id'),
          );
        }
      case PendingKind.update:
        if (!updateStillWins(op, server?[op.taskId])) {
          _log('goals.sync.lostConflict', op.taskId);
          return;
        }
        final changes = _serverColumns(op.changes);
        if (changes.isNotEmpty) await _remote.updateGoal(op.taskId, changes);
      case PendingKind.delete:
        await _remote.deleteGoal(op.taskId);
    }
  }

  static Map<String, dynamic> _serverColumns(Map<String, dynamic> changes) => {
    for (final e in changes.entries)
      if (!_localOnly.contains(e.key)) e.key: e.value,
  };

  static void _log(String operation, String detail) => LoggerService.instance
      .warning('Goal sync', data: {'operation': operation, 'detail': detail});
}
