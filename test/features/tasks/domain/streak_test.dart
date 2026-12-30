import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/features/tasks/domain/entities/task_entity.dart';
import 'package:kairotasks/features/tasks/domain/streak.dart';

void main() {
  final today = DateTime(2026, 10, 20, 15);
  DateTime day(int d) => DateTime(2026, 10, d, 9);

  TaskEntity done(DateTime when, {String owner = 'me'}) => TaskEntity(
    id: '$when$owner',
    ownerId: owner,
    title: 't',
    createdAt: DateTime(2026),
    status: TaskStatus.completed,
    completedAt: when,
  );

  group('fromDays', () {
    test('counts consecutive days ending today', () {
      expect(Streak.fromDays([day(20), day(19), day(18)], today), 3);
    });

    test('a streak ending yesterday is still alive', () {
      expect(Streak.fromDays([day(19), day(18)], today), 2);
    });

    test('a gap breaks it', () {
      expect(Streak.fromDays([day(20), day(18)], today), 1);
      expect(Streak.fromDays([day(17)], today), 0);
    });

    test('several completions on one day count once', () {
      expect(Streak.fromDays([day(20), DateTime(2026, 10, 20, 22)], today), 1);
    });

    test('crosses month boundaries', () {
      expect(
        Streak.fromDays([
          DateTime(2026, 11, 1),
          DateTime(2026, 10, 31),
        ], DateTime(2026, 11, 1, 12)),
        2,
      );
    });

    test('no days, no streak', () {
      expect(Streak.fromDays(const [], today), 0);
    });
  });

  test('only my own completed tasks count', () {
    final tasks = [
      done(day(20)),
      done(day(19), owner: 'ana'),
      TaskEntity(id: 'p', ownerId: 'me', title: 'p', createdAt: day(19)),
    ];
    expect(Streak.forTasks(tasks, 'me', today), 1);
    expect(Streak.completedToday(tasks, 'me', today), isTrue);
    expect(Streak.completedToday(tasks, 'ana', today), isFalse);
  });

  test('future completion dates are ignored', () {
    expect(Streak.forTasks([done(day(25))], 'me', today), 0);
  });

  group('stored days', () {
    DateTime d(int y, int m, int dd) => DateTime(y, m, dd);

    test('best is the longest run, across a month change', () {
      expect(Streak.best(const []), 0);
      expect(Streak.best([d(2026, 10, 3)]), 1);
      expect(
        Streak.best([
          d(2026, 9, 29),
          d(2026, 9, 30),
          d(2026, 10, 1),
          d(2026, 10, 2),
          d(2026, 10, 10),
          d(2026, 10, 11),
        ]),
        4,
      );
    });

    test('a run over the daylight-saving change still counts', () {
      // Europe and the US move their clocks on these weekends.
      final days = [d(2026, 10, 24), d(2026, 10, 25), d(2026, 10, 26)];
      expect(Streak.best(days), 3);
      expect(Streak.fromDays(days, DateTime(2026, 10, 26, 22)), 3);
    });

    test('week runs Monday to Sunday', () {
      final week = Streak.week(DateTime(2026, 12, 30, 18));
      expect(week.first, d(2026, 12, 28));
      expect(week.last, d(2027, 1, 3));
      expect(week, hasLength(7));
    });

    test('month starts with the right empty cells', () {
      final december = Streak.month(2026, 12);
      expect(december.leading, 1); // 1 December 2026 is a Tuesday.
      expect(december.days, hasLength(31));
      expect(Streak.month(2027, 2).days, hasLength(28));
    });

    test('milestones mark the day each one was reached', () {
      final run = [for (var i = 1; i <= 31; i++) d(2026, 12, i)];
      expect(Streak.milestoneDays(run), {d(2026, 12, 7), d(2026, 12, 30)});
      expect(Streak.isMilestone(7), isTrue);
      expect(Streak.isMilestone(8), isFalse);
      expect(Streak.nextMilestone(30), 100);
      expect(Streak.nextMilestone(365), isNull);
    });

    test('day keys round-trip', () {
      expect(Streak.dayKey(DateTime(2027, 1, 5, 23, 59)), '2027-01-05');
      expect(Streak.parseDay('2027-01-05'), d(2027, 1, 5));
    });

    test('counts by day are my own completions', () {
      final counts = Streak.countsByDay([
        done(day(19)),
        done(day(19)),
        done(day(19), owner: 'ana'),
      ], 'me');
      expect(counts, {DateTime(2026, 10, 19): 2});
    });
  });

  group('lostRun', () {
    test('is the run that ended before yesterday', () {
      final lost = Streak.lostRun([day(14), day(15), day(16), day(17)], today);
      expect(lost?.length, 4);
      expect(lost?.lastDay, DateTime(2026, 10, 17));
    });

    test('is null while the streak is alive (yesterday or today)', () {
      expect(Streak.lostRun([day(18), day(19)], today), isNull);
      expect(Streak.lostRun([day(19), day(20)], today), isNull);
    });

    test('is null for a single day, an empty history or future days', () {
      expect(Streak.lostRun([day(10)], today), isNull);
      expect(Streak.lostRun(const [], today), isNull);
      expect(Streak.lostRun([day(25), day(26)], today), isNull);
    });

    test('is null when the run ended more than a week ago', () {
      expect(Streak.lostRun([day(11), day(12)], today), isNull);
      expect(Streak.lostRun([day(12), day(13)], today)?.length, 2);
    });
  });
}
