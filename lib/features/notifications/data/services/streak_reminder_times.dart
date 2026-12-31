/// When the two streak notifications fire for a streak not earned today
/// (docs/specs/groups-goals/SPEC-streak.md, criterion 5).
///
/// - `close`: today at [reminderHour], an hour before the streak is lost; null once
///   it has passed, since a reminder for tomorrow would talk about a streak
///   already lost at midnight.
/// - `lost`: one second past tonight's midnight, when the streak is gone.
({DateTime? close, DateTime lost}) streakReminderTimes(DateTime now) {
  final close = DateTime(now.year, now.month, now.day, reminderHour);
  return (
    close: close.isAfter(now) ? close : null,
    lost: DateTime(now.year, now.month, now.day + 1, 0, 0, 1),
  );
}

/// The hour of the "about to lose your streak" warning (local time).
const reminderHour = 23;
