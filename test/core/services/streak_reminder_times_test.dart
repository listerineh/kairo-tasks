import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/services/streak_reminder_times.dart';

void main() {
  test('the reminder is at 20:00 today and the loss right after midnight', () {
    final times = streakReminderTimes(DateTime(2026, 12, 30, 9));
    expect(times.close, DateTime(2026, 12, 30, 20));
    expect(times.lost, DateTime(2026, 12, 31, 0, 0, 1));
  });

  test('after 20:00 there is no reminder for tomorrow', () {
    final times = streakReminderTimes(DateTime(2026, 12, 30, 21, 5));
    expect(times.close, isNull);
    expect(times.lost, DateTime(2026, 12, 31, 0, 0, 1));
  });

  test('the last day of the year rolls into the next', () {
    expect(
      streakReminderTimes(DateTime(2026, 12, 31, 8)).lost,
      DateTime(2027, 1, 1, 0, 0, 1),
    );
  });
}
