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

/// The on-device database (`kairo.sqlite`). Every table is keyed by user,
/// so another account on the same phone never reads someone else's rows.
@DriftDatabase(
  tables: [CachedTasks, OutboxOps, CacheEntries, CachedGoals, GoalOutboxOps],
)
class AppDatabase extends _$AppDatabase {
  /// [executor] is for tests (an in-memory database); the app opens the
  /// file in drift's background isolate.
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'kairo'));

  @override
  int get schemaVersion => 2;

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
      // Groups add their tables here as schema version 3...
    },
  );

  /// Forgets every row of [userId] (account deleted).
  Future<void> clearUser(String userId) => transaction(() async {
    await (delete(cachedTasks)..where((t) => t.userId.equals(userId))).go();
    await (delete(outboxOps)..where((t) => t.userId.equals(userId))).go();
    await (delete(cacheEntries)..where((t) => t.userId.equals(userId))).go();
    await (delete(cachedGoals)..where((t) => t.userId.equals(userId))).go();
    await (delete(goalOutboxOps)..where((t) => t.userId.equals(userId))).go();
  });
}
