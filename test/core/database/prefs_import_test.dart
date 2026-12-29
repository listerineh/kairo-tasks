import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/cache/json_cache.dart';
import 'package:kairotasks/core/database/app_database.dart';
import 'package:kairotasks/core/database/prefs_import.dart';
import 'package:kairotasks/features/tasks/data/datasources/task_local_store.dart';
import 'package:kairotasks/features/tasks/data/sync/pending_op.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/test_database.dart';

void main() {
  late AppDatabase db;
  late DriftTaskLocalStore tasks;
  late JsonCache cache;

  final op = PendingOp(
    kind: PendingKind.delete,
    taskId: 'a',
    at: DateTime.utc(2026, 10, 22),
  );

  Map<String, Object> legacy() => {
    'tasks_cache_v1_me': jsonEncode([
      {'id': 'a', 'title': 'A'},
    ]),
    'tasks_outbox_v1_me': jsonEncode([op.toJson()]),
    'json_cache_v1.me.friends': jsonEncode([
      {'id': 'f'},
    ]),
    'theme_mode': 'dark',
  };

  setUp(() {
    db = testDatabase();
    tasks = DriftTaskLocalStore(db);
    cache = JsonCache(db);
  });

  tearDown(() => db.close());

  PrefsImport import() => PrefsImport(db, tasks, cache);

  test('moves the old keys into the tables and removes them', () async {
    SharedPreferences.setMockInitialValues(legacy());
    await import().run();

    expect(await tasks.readRows('me'), [
      {'id': 'a', 'title': 'A'},
    ]);
    expect(await tasks.readOutbox('me'), [op]);
    expect(await cache.read('me', 'friends'), [
      {'id': 'f'},
    ]);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {'theme_mode', PrefsImport.doneFlag});
  });

  test('runs once', () async {
    SharedPreferences.setMockInitialValues(legacy());
    await import().run();
    await tasks.clear('me');

    // Even if an old key came back, a second run does nothing.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('tasks_cache_v1_me', '[{"id":"x"}]');
    await import().run();
    expect(await tasks.readRows('me'), isNull);
  });

  test('a failed import keeps the old keys for the next launch', () async {
    SharedPreferences.setMockInitialValues({
      ...legacy(),
      // Not a list: the import throws halfway.
      'tasks_outbox_v1_other': jsonEncode({'broken': true}),
    });
    await expectLater(import().run(), throwsA(anything));

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('tasks_outbox_v1_me'), isNotNull);
    expect(prefs.getBool(PrefsImport.doneFlag), isNull);
    // Nothing half-written: the transaction rolled back.
    expect(await tasks.readOutbox('me'), isEmpty);
  });

  test('a value that no longer parses is skipped', () async {
    SharedPreferences.setMockInitialValues({
      ...legacy(),
      'json_cache_v1.me.profile': '{not json',
    });
    await import().run();
    expect(await cache.read('me', 'profile'), isNull);
    expect(await tasks.readRows('me'), isNotNull);
  });
}
