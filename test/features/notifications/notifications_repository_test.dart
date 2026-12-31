import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/cache/json_cache.dart';
import 'package:kairotasks/core/errors/exceptions.dart';
import 'package:kairotasks/features/notifications/data/repositories/notifications_repository_impl.dart';
import 'package:kairotasks/features/notifications/domain/entities/app_notification.dart';
import 'package:kairotasks/features/notifications/domain/entities/notification_settings.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/test_database.dart';
import 'fakes.dart';

void main() {
  late FakeRemote remote;
  late FakeNetwork network;
  late JsonCache cache;
  late NotificationsRepositoryImpl repo;

  NotificationsRepositoryImpl create() {
    final user = MockCurrentUser();
    when(() => user.id).thenReturn('me');
    return NotificationsRepositoryImpl(remote, cache, network, user);
  }

  setUp(() {
    final db = testDatabase();
    addTearDown(db.close);
    cache = JsonCache(db);
    network = FakeNetwork();
    remote = FakeRemote()
      ..rows = [
        {
          'id': 'n1',
          'type': 'nudge',
          'task_id': 't1',
          'data': {'task_title': 'Regar', 'count': 3},
          'read_at': null,
          'created_at': '2026-12-30T10:00:00Z',
          'actor': {'id': 'ana', 'username': 'ana', 'display_name': 'Ana'},
        },
      ];
    repo = create();
  });

  Future<List<AppNotification>> next({bool fresh = true}) async =>
      (await repo.watch().firstWhere((e) => e.fresh == fresh)).items;

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 50));

  test('reads a row with who, what and how many times', () async {
    final n = (await next()).single;
    expect(n.actor, ana);
    expect((n.taskTitle, n.count, n.read), ('Regar', 3, false));
  });

  test('shows the device copy with no connection', () async {
    await next();
    remote.online = false;
    expect((await next(fresh: false)).single.id, 'n1');
  });

  test(
    'offline with nothing stored fails, and loads when it is back',
    () async {
      remote.online = false;
      final events = <Object>[];
      final sub = repo.watch().listen(
        (e) => events.add(e.items.length),
        onError: events.add,
      );
      addTearDown(sub.cancel);
      await settle();
      expect(events.single, isA<NetworkException>());
      remote.online = true;
      network.changes.add(true);
      await settle();
      expect(events.last, 1);
    },
  );

  test('a mark made offline shows at once and is sent later', () async {
    final n = (await next()).single;
    remote.online = false;
    await repo.markRead([n]);
    await settle();
    expect((await next(fresh: false)).single.read, isTrue);
    expect(remote.marks, isEmpty);

    remote.online = true;
    network.changes.add(true);
    await settle();
    final (ids, upTo) = remote.marks.single;
    expect(ids, ['n1']);
    expect(upTo, DateTime.utc(2026, 12, 30, 10));
    expect((await next()).single.read, isTrue);
  });

  test('a repeat after the mark is unread again', () async {
    final n = (await next()).single;
    remote.online = false;
    await repo.markRead([n]);
    remote
      ..online = true
      ..rows.single['created_at'] = '2026-12-30T11:00:00Z';
    expect((await next()).single.read, isFalse);
  });

  test(
    'settings: defaults, then the server, and offline choices win',
    () async {
      expect(await repo.settings(), const NotificationSettings());
      remote.settings = {'social': 'none', 'quiet_start': '23:30:00'};
      final fromServer = await repo.watchSettings().skip(1).first;
      expect(fromServer.social, NotificationLevel.none);
      expect(fromServer.quietStart.value, 23 * 60 + 30);

      remote.online = false;
      await repo.saveSettings(fromServer.copyWith(hideContent: true));
      await settle();
      expect(remote.settings!['hide_content'], isNull);

      remote.online = true;
      network.changes.add(true);
      await settle();
      expect(remote.settings!['hide_content'], isTrue);
      expect(remote.settings!['quiet_start'], '23:30');
      expect(remote.settings!['user_id'], 'me');
    },
  );

  // Signing out waits for this; it used to wait forever.
  test('following can be stopped while nothing happens', () async {
    for (final stream in [repo.watchSettings(), repo.watch()]) {
      final sub = stream.listen((_) {});
      await settle();
      await sub.cancel().timeout(const Duration(seconds: 1));
    }
  });
}
