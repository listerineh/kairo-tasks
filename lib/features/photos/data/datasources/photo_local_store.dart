import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:equatable/equatable.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/database/app_database.dart';

enum PhotoOpKind { upload, delete }

/// One photo change waiting for the server.
class PhotoOp extends Equatable {
  const PhotoOp({
    required this.kind,
    required this.taskId,
    required this.at,
    this.changes = const {},
  });

  final PhotoOpKind kind;
  final String taskId;
  final DateTime at;

  /// upload: the photo row (with `_local`, `_local_thumb` and `_replaces`);
  /// delete: `paths`, the bucket files to remove.
  final Map<String, dynamic> changes;

  @override
  List<Object?> get props => [kind, taskId, at, changes];
}

/// The device copy of the photos I can see and the outbox of photo
/// changes.
abstract class PhotoLocalStore {
  /// The stored rows for [userId], or null if never fetched.
  Future<List<Map<String, dynamic>>?> readRows(String userId);

  Future<void> writeRows(String userId, List<Map<String, dynamic>> rows);

  Future<void> putRow(String userId, Map<String, dynamic> row);

  Future<void> removeRow(String userId, String taskId);

  Future<List<PhotoOp>> readOutbox(String userId);

  Future<void> writeOutbox(String userId, List<PhotoOp> ops);
}

@LazySingleton(as: PhotoLocalStore)
class DriftPhotoLocalStore implements PhotoLocalStore {
  DriftPhotoLocalStore(this._db);

  final AppDatabase _db;

  static const fetchedKey = '_photos_fetched';

  @override
  Future<List<Map<String, dynamic>>?> readRows(String userId) async {
    final rows = await (_db.select(
      _db.cachedTaskPhotos,
    )..where((t) => t.userId.equals(userId))).get();
    if (rows.isEmpty) {
      final fetched =
          await (_db.select(_db.cacheEntries)..where(
                (e) => e.userId.equals(userId) & e.entryKey.equals(fetchedKey),
              ))
              .getSingleOrNull();
      if (fetched == null) return null;
    }
    return [
      for (final r in rows)
        if (_decode(r.data) case final row?) row,
    ];
  }

  @override
  Future<void> writeRows(String userId, List<Map<String, dynamic>> rows) =>
      _db.transaction(() async {
        await (_db.delete(
          _db.cachedTaskPhotos,
        )..where((t) => t.userId.equals(userId))).go();
        await _db.batch((b) {
          b.insertAll(_db.cachedTaskPhotos, [
            for (final row in rows) _companion(userId, row),
          ], mode: InsertMode.insertOrReplace);
        });
        await _db
            .into(_db.cacheEntries)
            .insertOnConflictUpdate(
              CacheEntriesCompanion.insert(
                userId: userId,
                entryKey: fetchedKey,
                value: 'true',
                updatedAt: DateTime.now(),
              ),
            );
      });

  @override
  Future<void> putRow(String userId, Map<String, dynamic> row) => _db
      .into(_db.cachedTaskPhotos)
      .insertOnConflictUpdate(_companion(userId, row));

  @override
  Future<void> removeRow(String userId, String taskId) =>
      (_db.delete(_db.cachedTaskPhotos)..where(
            (t) => t.userId.equals(userId) & t.taskId.equals(taskId),
          ))
          .go();

  @override
  Future<List<PhotoOp>> readOutbox(String userId) async {
    final rows =
        await (_db.select(_db.photoOutboxOps)
              ..where((o) => o.userId.equals(userId))
              ..orderBy([(o) => OrderingTerm.asc(o.seq)]))
            .get();
    return [
      for (final r in rows)
        if (_op(r) case final op?) op,
    ];
  }

  @override
  Future<void> writeOutbox(String userId, List<PhotoOp> ops) =>
      _db.transaction(() async {
        await (_db.delete(
          _db.photoOutboxOps,
        )..where((o) => o.userId.equals(userId))).go();
        await _db.batch((b) {
          b.insertAll(_db.photoOutboxOps, [
            for (final op in ops)
              PhotoOutboxOpsCompanion.insert(
                userId: userId,
                taskId: op.taskId,
                kind: op.kind.name,
                at: op.at.toUtc().toIso8601String(),
                changes: jsonEncode(op.changes),
              ),
          ]);
        });
      });

  static CachedTaskPhotosCompanion _companion(
    String userId,
    Map<String, dynamic> row,
  ) => CachedTaskPhotosCompanion.insert(
    userId: userId,
    taskId: row['task_id'] as String,
    data: jsonEncode(row),
  );

  static PhotoOp? _op(PhotoOutboxRow r) {
    try {
      return PhotoOp(
        kind: PhotoOpKind.values.byName(r.kind),
        taskId: r.taskId,
        at: DateTime.parse(r.at),
        changes: Map<String, dynamic>.from(jsonDecode(r.changes) as Map),
      );
    } on Object {
      return null;
    }
  }

  static Map<String, dynamic>? _decode(String raw) {
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } on FormatException {
      return null;
    }
  }
}
