import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/features/goals/domain/entities/goal.dart';
import 'package:kairotasks/features/goals/domain/goal_dates.dart';
import 'package:kairotasks/features/goals/domain/goal_progress.dart';
import 'package:kairotasks/features/tasks/domain/entities/task_entity.dart';

void main() {
  final goal = Goal(
    id: 'g',
    ownerId: 'me',
    title: 'Mudarme',
    createdAt: DateTime(2026),
    dueDate: DateTime(2027, 1, 30),
  );

  TaskEntity task(
    String id, {
    String? goalId = 'g',
    bool done = false,
    DateTime? due,
    DateTime? start,
    DateTime? completedAt,
  }) => TaskEntity(
    id: id,
    ownerId: 'me',
    title: id,
    goalId: goalId,
    status: done ? TaskStatus.completed : TaskStatus.pending,
    dueDate: due,
    startDate: start,
    completedAt: completedAt,
    createdAt: DateTime(2026),
  );

  group('progressOf', () {
    test('counts only the goal tasks', () {
      final p = progressOf(goal, [
        task('a', done: true),
        task('b'),
        task('c', goalId: 'other', done: true),
        task('d', goalId: null),
      ]);
      expect(p, const GoalProgress(done: 1, total: 2));
      expect(p.ratio, 0.5);
      expect(p.left, 1);
      expect(p.isComplete, isFalse);
    });

    test('an empty goal is never complete', () {
      final p = progressOf(goal, const []);
      expect(p.isComplete, isFalse);
      expect(p.ratio, 0);
    });

    test('all done is complete', () {
      expect(progressOf(goal, [task('a', done: true)]).isComplete, isTrue);
    });
  });

  test('tasksOf: pending by date, undated last, then done newest first', () {
    final list = tasksOf(goal, [
      task('undated'),
      task('late', due: DateTime(2027, 1, 20)),
      task('soon', due: DateTime(2027, 1, 2)),
      task('old', done: true, completedAt: DateTime(2026, 12)),
      task('new', done: true, completedAt: DateTime(2026, 12, 20)),
      task('x', goalId: 'other'),
    ]);
    expect(list.map((t) => t.id), ['soon', 'late', 'undated', 'new', 'old']);
  });

  test('activeGoals: nearest due first, undated after', () {
    Goal g(String id, {DateTime? due, bool done = false}) => Goal(
      id: id,
      ownerId: 'me',
      title: id,
      createdAt: DateTime(2026),
      dueDate: due,
      completedAt: done ? DateTime(2026) : null,
    );
    final list = activeGoals([
      g('undated'),
      g('far', due: DateTime(2027, 6)),
      g('near', due: DateTime(2027, 1)),
      g('achieved', due: DateTime(2026, 12), done: true),
    ]);
    expect(list.map((g) => g.id), ['near', 'far', 'undated']);
  });

  group('completionChange', () {
    final now = DateTime(2026, 12, 29);
    test('sets completedAt the first time it is complete', () {
      expect(
        completionChange(goal, const GoalProgress(done: 2, total: 2), now),
        (completedAt: now),
      );
    });
    test('clears it when a task reopens', () {
      final achieved = Goal(
        id: 'g',
        ownerId: 'me',
        title: 'x',
        createdAt: DateTime(2026),
        completedAt: DateTime(2026, 12),
      );
      expect(
        completionChange(achieved, const GoalProgress(done: 1, total: 2), now),
        (completedAt: null),
      );
    });
    test('no change otherwise', () {
      expect(
        completionChange(goal, const GoalProgress(done: 1, total: 2), now),
        isNull,
      );
    });
  });

  group('due dates', () {
    test('an undated task takes the goal day', () {
      expect(inheritedDue(goal, task('a')), DateTime(2027, 1, 30));
    });
    test('a task with its own date keeps it', () {
      expect(inheritedDue(goal, task('a', due: DateTime(2027))), isNull);
      expect(inheritedDue(goal, task('a', start: DateTime(2027))), isNull);
    });
    test('the form helper follows the same rule', () {
      expect(inheritedDueFor(DateTime(2027)), DateTime(2027));
      expect(inheritedDueFor(DateTime(2027), taskDue: DateTime(2026)), isNull);
      expect(inheritedDueFor(null), isNull);
    });

    test('moving the goal date moves undated and inherited tasks only', () {
      final moved = redate(
        goal,
        [
          task('undated'),
          task('inherited', due: DateTime(2027, 1, 30)),
          task('timed', due: DateTime(2027, 1, 30, 10)),
          task('own', due: DateTime(2027, 1, 12)),
          task('done', done: true),
          task('other', goalId: 'x'),
        ],
        from: DateTime(2027, 1, 30),
        to: DateTime(2027, 2, 14),
      );
      expect(moved, {
        'undated': DateTime(2027, 2, 14),
        'inherited': DateTime(2027, 2, 14),
      });
    });

    test('removing or keeping the date moves nothing', () {
      final tasks = [task('undated')];
      expect(
        redate(goal, tasks, from: DateTime(2027, 1, 30), to: null),
        isEmpty,
      );
      expect(
        redate(
          goal,
          tasks,
          from: DateTime(2027, 1, 30),
          to: DateTime(2027, 1, 30),
        ),
        isEmpty,
      );
    });
  });
}
