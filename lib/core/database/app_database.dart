import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// The last task rows fetched from the server, one per task and user.
/// Filterable columns are copied out of [data], which keeps the full row.
@DataClassName('CachedTaskRow')
@TableIndex(name: 'cached_tasks_user_due', columns: {#userId, #dueDate})
@TableIndex(name: 'cached_tasks_user_status', columns: {#userId, #status})
class CachedTasks extends Table {
  TextColumn get userId => text()();
  TextColumn get id => text()();

  /// Server order, so rows read back as they were fetched.
  IntColumn get position => integer()();
  TextColumn get status => text().nullable()();

  /// ISO 8601 strings as the server sends them; they sort as text.
  TextColumn get dueDate => text().nullable()();
  TextColumn get updatedAt => text().nullable()();

  /// The whole row as JSON.
  TextColumn get data => text()();

  @override
  Set<Column> get primaryKey => {userId, id};
}

/// Task changes not confirmed by the server yet, in the order they happened.
@DataClassName('OutboxRow')
@TableIndex(name: 'outbox_user', columns: {#userId})
class OutboxOps extends Table {
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get userId => text()();
  TextColumn get taskId => text()();
  TextColumn get kind => text()();

  /// ISO 8601 with milliseconds (last-write-wins compares it).
  TextColumn get at => text()();
  TextColumn get changes => text()();
  TextColumn get shares => text().nullable()();
}

/// The last good copy of data read from the server (profile, friends,
/// friends' calendar), one JSON value per user and key.
@DataClassName('CacheEntry')
class CacheEntries extends Table {
  TextColumn get userId => text()();
  TextColumn get entryKey => text()();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {userId, entryKey};
}

/// The last goal rows fetched from the server, one per goal and user.
@DataClassName('CachedGoalRow')
class CachedGoals extends Table {
  TextColumn get userId => text()();
  TextColumn get id => text()();
  IntColumn get position => integer()();
  TextColumn get updatedAt => text().nullable()();

  /// The whole row as JSON.
  TextColumn get data => text()();

  @override
  Set<Column> get primaryKey => {userId, id};
}

/// Goal changes not confirmed by the server yet, in order (same rules as
/// the task outbox).
@DataClassName('GoalOutboxRow')
@TableIndex(name: 'goal_outbox_user', columns: {#userId})
class GoalOutboxOps extends Table {
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get userId => text()();
  TextColumn get goalId => text()();
  TextColumn get kind => text()();
  TextColumn get at => text()();
  TextColumn get changes => text()();
}

/// Photos of tasks I can see, one per task (the server row as JSON, plus
/// the paths of this device's copies under `_local` and `_local_thumb`).
class CachedTaskPhotos extends Table {
  TextColumn get userId => text()();
  TextColumn get taskId => text()();
  TextColumn get data => text()();

  @override
  Set<Column> get primaryKey => {userId, taskId};
}

/// Photo uploads and removals not confirmed by the server yet, in order.
@DataClassName('PhotoOutboxRow')
@TableIndex(name: 'photo_outbox_user', columns: {#userId})
class PhotoOutboxOps extends Table {
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get userId => text()();
  TextColumn get taskId => text()();

  /// `upload` or `delete`.
  TextColumn get kind => text()();
  TextColumn get at => text()();

  /// The photo row (upload) or the file paths to remove (delete), as JSON.
  TextColumn get changes => text()();
}

/// Days on which the user earned their streak (`streak_days` on the
/// server). Written once, never removed; [synced] is false until the server
/// has the row.
@DataClassName('StreakDayRow')
class StreakDays extends Table {
  TextColumn get userId => text()();

  /// The local date, `yyyy-MM-dd`.
  TextColumn get day => text()();

  /// ISO 8601 UTC time of the day's first completion.
  TextColumn get earnedAt => text()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {userId, day};
}

/// My reactions not confirmed by the server yet: one row per card, with the
/// last choice.
@DataClassName('PendingReactionRow')
class PendingReactions extends Table {
  TextColumn get userId => text()();

  /// `activity:<id>`, or `day:<person>:<yyyy-MM-dd>`.
  TextColumn get target => text()();

  /// Null: take it back.
  TextColumn get kind => text().nullable()();

  @override
  Set<Column> get primaryKey => {userId, target};
}

/// The on-device database (`kairo.sqlite`). Every table is keyed by user,
/// so another account on the same phone never reads someone else's rows.
@DriftDatabase(
  tables: [
    CachedTasks,
    OutboxOps,
    CacheEntries,
    CachedGoals,
    GoalOutboxOps,
    CachedTaskPhotos,
    PhotoOutboxOps,
    StreakDays,
    PendingReactions,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// [executor] is for tests (an in-memory database); the app opens the
  /// file in drift's background isolate.
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'kairo'));

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      // v2: goals.
      if (from < 2) {
        await m.createTable(cachedGoals);
        await m.createTable(goalOutboxOps);
        await m.createIndex(goalOutboxUser);
      }
      // v3: task photos.
      if (from < 3) {
        await m.createTable(cachedTaskPhotos);
        await m.createTable(photoOutboxOps);
        await m.createIndex(photoOutboxUser);
      }
      // v4: streak days.
      if (from < 4) {
        await m.createTable(streakDays);
      }
      // v5: reactions.
      if (from < 5) {
        await m.createTable(pendingReactions);
      }
      // Groups add their tables here as schema version 6...
    },
  );

  /// Forgets every row of [userId] (account deleted).
  Future<void> clearUser(String userId) => transaction(() async {
    await (delete(cachedTasks)..where((t) => t.userId.equals(userId))).go();
    await (delete(outboxOps)..where((t) => t.userId.equals(userId))).go();
    await (delete(cacheEntries)..where((t) => t.userId.equals(userId))).go();
    await (delete(cachedGoals)..where((t) => t.userId.equals(userId))).go();
    await (delete(goalOutboxOps)..where((t) => t.userId.equals(userId))).go();
    await (delete(
      cachedTaskPhotos,
    )..where((t) => t.userId.equals(userId))).go();
    await (delete(photoOutboxOps)..where((t) => t.userId.equals(userId))).go();
    await (delete(streakDays)..where((t) => t.userId.equals(userId))).go();
    await (delete(
      pendingReactions,
    )..where((t) => t.userId.equals(userId))).go();
  });
}
