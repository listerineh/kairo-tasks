import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/database/app_database.dart';
import '../../../tasks/data/sync/pending_op.dart';

/// The device copy of a user's goals and the outbox of goal changes. A
/// [PendingOp]'s `taskId` holds the goal id here: the queue rules are the
/// same as for tasks.
abstract class GoalLocalStore {
  /// The last rows fetched for [userId], or null if never fetched.
  Future<List<Map<String, dynamic>>?> readRows(String userId);

  Future<void> writeRows(String userId, List<Map<String, dynamic>> rows);

  Future<List<PendingOp>> readOutbox(String userId);

  Future<void> writeOutbox(String userId, List<PendingOp> ops);
}

@LazySingleton(as: GoalLocalStore)
class DriftGoalLocalStore implements GoalLocalStore {
  DriftGoalLocalStore(this._db);

  final AppDatabase _db;

  static const fetchedKey = '_goals_fetched';

  @override
  Future<List<Map<String, dynamic>>?> readRows(String userId) async {
    final rows =
        await (_db.select(_db.cachedGoals)
              ..where((t) => t.userId.equals(userId))
              ..orderBy([(t) => OrderingTerm.asc(t.position)]))
            .get();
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
          _db.cachedGoals,
        )..where((t) => t.userId.equals(userId))).go();
        await _db.batch((b) {
          b.insertAll(_db.cachedGoals, [
            for (final (i, row) in rows.indexed)
              CachedGoalsCompanion.insert(
                userId: userId,
                id: row['id'] as String,
                position: i,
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
    final rows =
        await (_db.select(_db.goalOutboxOps)
              ..where((o) => o.userId.equals(userId))
              ..orderBy([(o) => OrderingTerm.asc(o.seq)]))
            .get();
    return [
      for (final r in rows)
        if (_op(r) case final op?) op,
    ];
  }

  /// Goals are few, so the outbox is simply rewritten.
  @override
  Future<void> writeOutbox(String userId, List<PendingOp> ops) =>
      _db.transaction(() async {
        await (_db.delete(
          _db.goalOutboxOps,
        )..where((o) => o.userId.equals(userId))).go();
        await _db.batch((b) {
          b.insertAll(_db.goalOutboxOps, [
            for (final op in ops)
              GoalOutboxOpsCompanion.insert(
                userId: userId,
                goalId: op.taskId,
                kind: op.kind.name,
                at: op.at.toUtc().toIso8601String(),
                changes: jsonEncode(op.changes),
              ),
          ]);
        });
      });

  static PendingOp? _op(GoalOutboxRow r) {
    try {
      return PendingOp.fromJson({
        'kind': r.kind,
        'task_id': r.goalId,
        'at': r.at,
        'changes': jsonDecode(r.changes),
      });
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
