import 'package:drift/drift.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/database/app_database.dart';

/// One earned day as stored on the device.
class StoredStreakDay {
  const StoredStreakDay(this.day, this.earnedAt, {this.synced = false});

  /// `yyyy-MM-dd`, the local date.
  final String day;

  /// ISO 8601 UTC.
  final String earnedAt;
  final bool synced;
}

/// The device copy of a user's earned days. Rows are only ever added.
abstract class StreakLocalStore {
  Future<List<StoredStreakDay>> readDays(String userId);

  /// Adds the days that are not stored yet; returns how many were new.
  Future<int> addDays(String userId, List<StoredStreakDay> days);

  Future<void> markSynced(String userId, List<String> days);

  Future<bool> backfilled(String userId);

  Future<void> setBackfilled(String userId);
}

@LazySingleton(as: StreakLocalStore)
class DriftStreakLocalStore implements StreakLocalStore {
  DriftStreakLocalStore(this._db);

  final AppDatabase _db;

  static const backfilledKey = '_streak_backfilled';

  @override
  Future<List<StoredStreakDay>> readDays(String userId) async {
    final rows =
        await (_db.select(_db.streakDays)
              ..where((t) => t.userId.equals(userId))
              ..orderBy([(t) => OrderingTerm.asc(t.day)]))
            .get();
    return [
      for (final r in rows)
        StoredStreakDay(r.day, r.earnedAt, synced: r.synced),
    ];
  }

  @override
  Future<int> addDays(String userId, List<StoredStreakDay> days) =>
      _db.transaction(() async {
        // insertOrIgnore returns a row id even when it ignores, so count
        // the rows before and after.
        Future<int> count() async {
          final n = _db.streakDays.day.count();
          final row =
              await (_db.selectOnly(_db.streakDays)
                    ..addColumns([n])
                    ..where(_db.streakDays.userId.equals(userId)))
                  .getSingle();
          return row.read(n) ?? 0;
        }

        final before = await count();
        await _db.batch(
          (b) => b.insertAll(_db.streakDays, [
            for (final d in days)
              StreakDaysCompanion.insert(
                userId: userId,
                day: d.day,
                earnedAt: d.earnedAt,
                synced: Value(d.synced),
              ),
          ], mode: InsertMode.insertOrIgnore),
        );
        return await count() - before;
      });

  @override
  Future<void> markSynced(String userId, List<String> days) =>
      (_db.update(_db.streakDays)
            ..where((t) => t.userId.equals(userId) & t.day.isIn(days)))
          .write(const StreakDaysCompanion(synced: Value(true)));

  @override
  Future<bool> backfilled(String userId) async =>
      await (_db.select(_db.cacheEntries)..where(
            (e) => e.userId.equals(userId) & e.entryKey.equals(backfilledKey),
          ))
          .getSingleOrNull() !=
      null;

  @override
  Future<void> setBackfilled(String userId) => _db
      .into(_db.cacheEntries)
      .insertOnConflictUpdate(
        CacheEntriesCompanion.insert(
          userId: userId,
          entryKey: backfilledKey,
          value: 'true',
          updatedAt: DateTime.now(),
        ),
      );
}
