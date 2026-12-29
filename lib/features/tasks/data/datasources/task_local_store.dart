import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/database/app_database.dart';
import '../sync/pending_op.dart';

/// The device copy of a user's tasks (the last server rows, as fetched) and
/// the outbox of changes not confirmed yet. Keyed per user, so another
/// account on the same device never sees them.
abstract class TaskLocalStore {
  /// The last rows fetched for [userId], or null if there are none yet.
  Future<List<Map<String, dynamic>>?> readRows(String userId);

  Future<void> writeRows(String userId, List<Map<String, dynamic>> rows);

  Future<List<PendingOp>> readOutbox(String userId);

  Future<void> writeOutbox(String userId, List<PendingOp> ops);

  /// Forgets everything stored for [userId].
  Future<void> clear(String userId);
}

@LazySingleton(as: TaskLocalStore)
class DriftTaskLocalStore implements TaskLocalStore {
  DriftTaskLocalStore(this._db);

  final AppDatabase _db;

  /// Set once rows were written, so an empty list ("no tasks") reads back
  /// as empty instead of null ("never fetched").
  static const fetchedKey = '_tasks_fetched';

  @override
  Future<List<Map<String, dynamic>>?> readRows(String userId) async {
    final rows =
        await (_db.select(_db.cachedTasks)
              ..where((t) => t.userId.equals(userId))
              ..orderBy([(t) => OrderingTerm.asc(t.position)]))
            .get();
    if (rows.isEmpty && !await _fetched(userId)) return null;
    return [
      for (final r in rows)
        if (_decodeMap(r.data) case final row?) row,
    ];
  }

  @override
  Future<void> writeRows(String userId, List<Map<String, dynamic>> rows) =>
      _db.transaction(() async {
        await (_db.delete(
          _db.cachedTasks,
        )..where((t) => t.userId.equals(userId))).go();
        await _db.batch((b) {
          b.insertAll(_db.cachedTasks, [
            for (final (i, row) in rows.indexed)
              CachedTasksCompanion.insert(
                userId: userId,
                id: row['id'] as String,
                position: i,
                status: Value(row['status'] as String?),
                dueDate: Value(row['due_date'] as String?),
                updatedAt: Value(row['updated_at'] as String?),
                data: jsonEncode(row),
              ),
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
  Future<List<PendingOp>> readOutbox(String userId) async {
    final rows = await _outboxRows(userId);
    return [
      for (final r in rows)
        if (_opFrom(r) case final op?) op,
    ];
  }

  /// Replaces the outbox with [ops] while touching only what changed: the
  /// outbox drains from the front and grows at the back, so usually a few
  /// rows are deleted or appended and the rest stay as they are.
  @override
  Future<void> writeOutbox(String userId, List<PendingOp> ops) =>
      _db.transaction(() async {
        final rows = await _outboxRows(userId);
        final existing = [for (final r in rows) _opFrom(r)];
        // Ops confirmed since the last write are gone from the front.
        var drop = ops.isEmpty ? rows.length : existing.indexOf(ops.first);
        if (drop < 0) drop = rows.length;
        var same = 0;
        while (drop + same < rows.length &&
            same < ops.length &&
            existing[drop + same] == ops[same]) {
          same++;
        }
        final stale = [
          for (final (i, r) in rows.indexed)
            if (i < drop || i >= drop + same) r.seq,
        ];
        if (stale.isNotEmpty) {
          await (_db.delete(
            _db.outboxOps,
          )..where((o) => o.seq.isIn(stale))).go();
        }
        await _db.batch((b) {
          b.insertAll(_db.outboxOps, [
            for (final op in ops.skip(same)) _companion(userId, op),
          ]);
        });
      });

  @override
  Future<void> clear(String userId) => _db.transaction(() async {
    await (_db.delete(
      _db.cachedTasks,
    )..where((t) => t.userId.equals(userId))).go();
    await (_db.delete(
      _db.outboxOps,
    )..where((o) => o.userId.equals(userId))).go();
    await (_db.delete(_db.cacheEntries)..where(
          (e) => e.userId.equals(userId) & e.entryKey.equals(fetchedKey),
        ))
        .go();
  });

  Future<bool> _fetched(String userId) async =>
      await (_db.select(_db.cacheEntries)..where(
            (e) => e.userId.equals(userId) & e.entryKey.equals(fetchedKey),
          ))
          .getSingleOrNull() !=
      null;

  Future<List<OutboxRow>> _outboxRows(String userId) =>
      (_db.select(_db.outboxOps)
            ..where((o) => o.userId.equals(userId))
            ..orderBy([(o) => OrderingTerm.asc(o.seq)]))
          .get();

  static OutboxOpsCompanion _companion(String userId, PendingOp op) {
    final json = op.toJson();
    return OutboxOpsCompanion.insert(
      userId: userId,
      taskId: op.taskId,
      kind: op.kind.name,
      at: op.at.toUtc().toIso8601String(),
      changes: jsonEncode(json['changes'] ?? const <String, dynamic>{}),
      shares: Value(op.shares == null ? null : jsonEncode(op.shares)),
    );
  }

  static PendingOp? _opFrom(OutboxRow r) {
    try {
      return PendingOp.fromJson({
        'kind': r.kind,
        'task_id': r.taskId,
        'at': r.at,
        'changes': jsonDecode(r.changes),
        'shares': r.shares == null ? null : jsonDecode(r.shares!),
      });
    } on Object {
      // A row that no longer parses (an old kind) is skipped, not fatal.
      return null;
    }
  }

  static Map<String, dynamic>? _decodeMap(String raw) {
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } on FormatException {
      return null;
    }
  }
}
