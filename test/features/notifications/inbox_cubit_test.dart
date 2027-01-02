import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/features/notifications/domain/entities/app_notification.dart';
import 'package:kairotasks/features/notifications/domain/notification_type.dart';
import 'package:kairotasks/features/notifications/presentation/cubit/inbox_cubit.dart';

import 'fakes.dart';

void main() {
  final now = DateTime(2026, 12, 30, 10);
  late FakeNotificationsRepository repo;
  late InboxCubit inbox;
  late List<String> banners;

  setUp(() {
    repo = FakeNotificationsRepository();
    inbox = InboxCubit(repo, clock: () => now);
    banners = [];
    inbox.arrivals.listen((n) => banners.add(n.id));
    inbox.follow();
    addTearDown(inbox.close);
  });

  Future<void> send(List<AppNotification> items, {bool fresh = true}) async {
    repo.inbox.add((items: items, fresh: fresh));
    await pumpEventQueue();
  }

  test('counts the unread', () async {
    await send([notification('a'), notification('b', read: true)]);
    expect(inbox.state.unread, 1);
    expect(inbox.state.loaded, isTrue);
  });

  test('with nothing stored and no server it says so, then recovers', () async {
    repo.inbox.addError(Exception());
    await pumpEventQueue();
    expect(inbox.state.unavailable, isTrue);
    await send([]);
    expect(inbox.state, const InboxState(loaded: true));
  });

  test('the banner is only for what arrives while open', () async {
    await send([notification('old', at: now)]);
    expect(banners, isEmpty);
    await send([notification('new', at: now), notification('old', at: now)]);
    expect(banners, ['new']);
    await send([notification('new', at: now), notification('old', at: now)]);
    expect(banners, ['new']);
  });

  test('a repeat shows again; late, read and celebrated ones do not', () async {
    await send([notification('a', at: now.subtract(const Duration(hours: 1)))]);
    await send([notification('a', at: now, count: 2)]);
    expect(banners, ['a']);
    await send([
      notification('late', at: now.subtract(const Duration(minutes: 5))),
      notification('read', at: now, read: true),
      notification('streak', at: now, type: NotificationType.streakMilestone),
    ]);
    expect(banners, ['a']);
  });

  test('reactions to one card give one banner, not one per person', () async {
    const type = NotificationType.reaction;
    await send([]);
    await send([notification('a', at: now, type: type)]);
    await send([
      notification('b', at: now, type: type),
      notification(
        'a',
        at: now.add(const Duration(seconds: 9)),
        type: type,
        count: 2,
      ),
    ]);
    expect(banners, ['a', 'b']);
  });

  test('signing out empties it', () async {
    await send([notification('a')]);
    inbox.clear();
    expect(inbox.state, const InboxState());
  });
}
