import '../../tasks/domain/entities/task_entity.dart';
import 'entities/goal.dart';

/// The due date a task gets when it joins [goal]: the goal's day when the
/// task has no date of its own, otherwise null (it keeps its own).
DateTime? inheritedDue(Goal goal, TaskEntity task) =>
    task.dueDate == null && task.startDate == null ? goal.dueDate : null;

/// The same for a task still being written (the form), from its dates.
DateTime? inheritedDueFor(
  DateTime? goalDue, {
  DateTime? taskDue,
  DateTime? taskStart,
}) => taskDue == null && taskStart == null ? goalDue : null;

/// Tasks to move when [goal]'s date changes from [from] to [to]: those of
/// the goal still undone that have no date, or still sit on the old goal
/// day with no time of their own. Removing the date ([to] null) moves none.
Map<String, DateTime> redate(
  Goal goal,
  Iterable<TaskEntity> tasks, {
  required DateTime? from,
  required DateTime? to,
}) {
  if (to == null || _sameDay(from, to)) return const {};
  return {
    for (final t in tasks)
      if (t.goalId == goal.id &&
          t.status != TaskStatus.completed &&
          t.startDate == null &&
          (t.dueDate == null ||
              (_sameDay(t.dueDate, from) && _isMidnight(t.dueDate!))))
        t.id: DateTime(to.year, to.month, to.day),
  };
}

bool _sameDay(DateTime? a, DateTime? b) =>
    a != null &&
    b != null &&
    a.year == b.year &&
    a.month == b.month &&
    a.day == b.day;

bool _isMidnight(DateTime d) => d.hour == 0 && d.minute == 0;
