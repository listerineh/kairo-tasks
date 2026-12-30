import 'entities/task_entity.dart';

/// Completion streaks, computed from the user's own completed tasks.
class Streak {
  const Streak._();

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// When a task counts as completed: the completion time if known.
  static DateTime completedOn(TaskEntity t) =>
      _day(t.completedAt ?? t.updatedAt ?? t.createdAt);

  /// Days in a row with at least one completion, ending today or yesterday
  /// (a streak survives until the end of the day after its last completion).
  static int fromDays(Iterable<DateTime> days, DateTime today) {
    final unique = days.map(_day).toSet();
    if (unique.isEmpty) return 0;
    final day = _day(today);
    final yesterday = DateTime(day.year, day.month, day.day - 1);
    var cursor = unique.contains(day) ? day : yesterday;
    var count = 0;
    while (unique.contains(cursor)) {
      count++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return count;
  }

  /// The run that went out: when neither [today] nor yesterday is earned,
  /// the last run of at least two days, with its last day. Null while the
  /// streak is alive, or when that run ended more than a week ago (old
  /// news after a long break).
  static ({DateTime lastDay, int length})? lostRun(
    Iterable<DateTime> days,
    DateTime today,
  ) {
    final day = _day(today);
    final yesterday = DateTime(day.year, day.month, day.day - 1);
    final past = days.map(_day).where((d) => !d.isAfter(day)).toSet();
    if (past.isEmpty || past.contains(day) || past.contains(yesterday)) {
      return null;
    }
    final last = past.reduce((a, b) => a.isAfter(b) ? a : b);
    if (last.isBefore(DateTime(day.year, day.month, day.day - 7))) return null;
    var length = 0;
    var cursor = last;
    while (past.contains(cursor)) {
      length++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return length < 2 ? null : (lastDay: last, length: length);
  }

  /// Completion days of [userId]'s own tasks, ignoring future dates.
  static Set<DateTime> completionDays(
    Iterable<TaskEntity> tasks,
    String userId,
    DateTime today,
  ) {
    final day = _day(today);
    return {
      for (final t in tasks)
        if (t.ownerId == userId && t.status == TaskStatus.completed)
          completedOn(t),
    }..removeWhere((d) => d.isAfter(day));
  }

  static int forTasks(
    Iterable<TaskEntity> tasks,
    String userId,
    DateTime now,
  ) => fromDays(completionDays(tasks, userId, now), now);

  static bool completedToday(
    Iterable<TaskEntity> tasks,
    String userId,
    DateTime now,
  ) => completionDays(tasks, userId, now).contains(_day(now));

  /// Days that get a bigger celebration and a mark in the calendar.
  static const milestones = [7, 30, 100, 365];

  static bool isMilestone(int streak) => milestones.contains(streak);

  /// The next milestone after [streak], or null past the last one.
  static int? nextMilestone(int streak) {
    for (final m in milestones) {
      if (m > streak) return m;
    }
    return null;
  }

  /// `yyyy-MM-dd` of [d]'s local date, as `streak_days.day` stores it.
  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// The local midnight of a `yyyy-MM-dd` key.
  static DateTime parseDay(String key) {
    final parts = key.split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  /// The longest run of consecutive days in [days], 0 when empty.
  static int best(Iterable<DateTime> days) {
    final sorted = days.map(_day).toSet().toList()..sort();
    var best = 0;
    var run = 0;
    DateTime? prev;
    for (final d in sorted) {
      final follows =
          prev != null && d == DateTime(prev.year, prev.month, prev.day + 1);
      run = follows ? run + 1 : 1;
      if (run > best) best = run;
      prev = d;
    }
    return best;
  }

  /// Monday to Sunday of the week holding [today].
  static List<DateTime> week(DateTime today) {
    final day = _day(today);
    final monday = DateTime(day.year, day.month, day.day - (day.weekday - 1));
    return [
      for (var i = 0; i < 7; i++)
        DateTime(monday.year, monday.month, monday.day + i),
    ];
  }

  /// The days of [month] in [year], with how many empty cells come before
  /// the 1st in a Monday-first grid.
  static ({int leading, List<DateTime> days}) month(int year, int month) {
    final first = DateTime(year, month);
    final count = DateTime(year, month + 1, 0).day;
    return (
      leading: first.weekday - 1,
      days: [for (var d = 1; d <= count; d++) DateTime(year, month, d)],
    );
  }

  /// The day on which each milestone of every run in [days] was reached.
  static Set<DateTime> milestoneDays(Iterable<DateTime> days) {
    final sorted = days.map(_day).toSet().toList()..sort();
    final out = <DateTime>{};
    var run = 0;
    DateTime? prev;
    for (final d in sorted) {
      final follows =
          prev != null && d == DateTime(prev.year, prev.month, prev.day + 1);
      run = follows ? run + 1 : 1;
      if (isMilestone(run)) out.add(d);
      prev = d;
    }
    return out;
  }

  /// How many of [userId]'s own tasks were completed each day.
  static Map<DateTime, int> countsByDay(
    Iterable<TaskEntity> tasks,
    String userId,
  ) {
    final out = <DateTime, int>{};
    for (final t in tasks) {
      if (t.ownerId == userId && t.status == TaskStatus.completed) {
        final day = completedOn(t);
        out[day] = (out[day] ?? 0) + 1;
      }
    }
    return out;
  }
}
