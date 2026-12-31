import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/features/notifications/data/services/local_scheduler.dart';
import 'package:kairotasks/features/notifications/domain/entities/notification_settings.dart';
import 'package:kairotasks/features/notifications/domain/notification_type.dart';
import 'package:kairotasks/features/tasks/domain/entities/task_entity.dart';
import 'package:kairotasks/generated/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  late FakeNotifier phone;
  late FakeNotificationsRepository repo;
  late LocalScheduler scheduler;
  var now = DateTime(2026, 12, 30, 10);

  final task = TaskEntity(
    id: 't1',
    ownerId: 'me',
    title: 'Dentista',
    dueDate: DateTime(2026, 12, 30, 23, 30),
    createdAt: DateTime(2026, 12, 29),
  );

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({'task_reminders_enabled': true});
    now = DateTime(2026, 12, 30, 10);
    phone = FakeNotifier();
    repo = FakeNotificationsRepository();
    scheduler = LocalScheduler(
      phone,
      repo,
      clock: () => now,
      l10n: () => lookupAppLocalizations(const Locale('es')),
    );
  });

  test('the 23:00 streak warning ignores quiet hours; "lost" waits', () async {
    await scheduler.scheduleStreak(days: 5, earnedToday: false);
    expect(
      phone.of(NotificationType.streakClose)!.at,
      DateTime(2026, 12, 30, 23),
    );
    expect(
      phone.of(NotificationType.streakLost)!.at,
      DateTime(2026, 12, 31, 8),
    );
  });

  test(
    'no streak warning once earned, without a streak or turned off',
    () async {
      await scheduler.scheduleStreak(days: 5, earnedToday: false);
      await scheduler.streakEarned(6);
      expect(phone.pending, isEmpty);

      await scheduler.scheduleStreak(days: 0, earnedToday: false);
      expect(phone.pending, isEmpty);

      repo.current = const NotificationSettings(
        streak: NotificationLevel.inApp,
      );
      await scheduler.scheduleStreak(days: 5, earnedToday: false);
      expect(phone.pending, isEmpty);
    },
  );

  test('a reminder I set keeps its time inside quiet hours', () async {
    await scheduler.scheduleTask(task);
    expect(phone.pending.values.map((s) => s.at), [
      DateTime(2026, 12, 30, 23, 15),
      DateTime(2026, 12, 30, 23, 30),
    ]);
  });

  test('hidden content never names the task', () async {
    repo.current = const NotificationSettings(hideContent: true);
    await scheduler.scheduleTask(task);
    await scheduler.remindIn(task, const Duration(minutes: 10));
    await scheduler.scheduleFocusEnd(
      after: const Duration(minutes: 25),
      taskTitle: 'Dentista',
    );
    expect(phone.pending, hasLength(4));
    for (final s in phone.pending.values) {
      expect('${s.title} ${s.body}', isNot(contains('Dentista')));
    }
  });

  test('tasks off: only what I ask for right now', () async {
    repo.current = const NotificationSettings(tasks: NotificationLevel.none);
    await scheduler.tasksLoaded([task]);
    await scheduler.scheduleTask(task);
    await scheduler.scheduleInactivity([task]);
    expect(phone.pending, isEmpty);
    await scheduler.remindIn(task, const Duration(minutes: 10));
    expect(phone.pending, hasLength(1));
  });

  test('the morning summary waits for the end of quiet hours', () async {
    repo.current = const NotificationSettings(quietEnd: DayMinute(9 * 60 + 30));
    await scheduler.tasksLoaded([task]);
    expect(
      phone.of(NotificationType.morningSummary)!.at,
      DateTime(2026, 12, 31, 9, 30),
    );
  });

  test('refresh follows a changed setting', () async {
    await scheduler.tasksLoaded([task]);
    await scheduler.scheduleStreak(days: 3, earnedToday: false);
    await scheduler.refresh();
    expect(phone.of(NotificationType.taskReminder), isNotNull);

    repo.current = const NotificationSettings(
      tasks: NotificationLevel.none,
      streak: NotificationLevel.none,
    );
    await scheduler.refresh();
    expect(phone.pending, isEmpty);
  });

  test('signing out leaves nothing behind', () async {
    await scheduler.tasksLoaded([task]);
    await scheduler.forget();
    expect(phone.pending, isEmpty);
  });

  group('afterQuiet', () {
    const s = NotificationSettings();

    test('overnight: evening goes to tomorrow, early morning to today', () {
      expect(s.afterQuiet(DateTime(2026, 12, 31, 22)), DateTime(2027, 1, 1, 8));
      expect(
        s.afterQuiet(DateTime(2026, 12, 31, 7, 59)),
        DateTime(2026, 12, 31, 8),
      );
      final free = DateTime(2026, 12, 31, 8);
      expect(s.afterQuiet(free), free);
    });

    test('off, or an empty range, moves nothing', () {
      final night = DateTime(2026, 12, 31, 23);
      expect(s.copyWith(quietHours: false).afterQuiet(night), night);
      expect(s.copyWith(quietStart: s.quietEnd).afterQuiet(night), night);
    });
  });
}
