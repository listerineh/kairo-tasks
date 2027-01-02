import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/cache/json_cache.dart';
import 'package:kairotasks/features/tasks/data/datasources/task_local_store.dart';

import '../../helpers/test_database.dart';

void main() {
  test('schema v5 creates every table', () async {
    final db = testDatabase();
    addTearDown(db.close);
    expect(db.schemaVersion, 5);
    final names = {
      for (final row
          in await db
              .customSelect(
                "SELECT name FROM sqlite_master WHERE type = 'table'",
              )
              .get())
        row.read<String>('name'),
    };
    expect(
      names,
      containsAll([
        'cached_tasks',
        'outbox_ops',
        'cache_entries',
        'cached_goals',
        'goal_outbox_ops',
        'cached_task_photos',
        'photo_outbox_ops',
        'streak_days',
      ]),
    );
  });

  test('clearUser forgets one account in every table', () async {
    final db = testDatabase();
    addTearDown(db.close);
    final tasks = DriftTaskLocalStore(db);
    final cache = JsonCache(db);
    await tasks.writeRows('me', [
      {'id': 'a'},
    ]);
    await cache.write('me', 'profile', {'id': 'me'});
    await cache.write('other', 'profile', {'id': 'other'});

    await db.clearUser('me');

    expect(await tasks.readRows('me'), isNull);
    expect(await cache.read('me', 'profile'), isNull);
    expect(await cache.read('other', 'profile'), {'id': 'other'});
  });
}
