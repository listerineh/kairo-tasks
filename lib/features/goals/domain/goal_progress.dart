import 'package:equatable/equatable.dart';

import '../../tasks/domain/entities/task_entity.dart';
import 'entities/goal.dart';

/// How far along a goal is: [done] of [total] tasks.
class GoalProgress extends Equatable {
  const GoalProgress({required this.done, required this.total});

  final int done;
  final int total;

  double get ratio => total == 0 ? 0 : done / total;

  /// A goal with tasks, all of them done. An empty goal is never complete.
  bool get isComplete => total > 0 && done == total;

  int get left => total - done;

  @override
  List<Object?> get props => [done, total];
}

/// Progress of [goal] over [tasks]: only tasks whose goalId is goal.id count.
GoalProgress progressOf(Goal goal, Iterable<TaskEntity> tasks) {
  var done = 0;
  var total = 0;
  for (final task in tasks) {
    if (task.goalId != goal.id) continue;
    total++;
    if (task.status == TaskStatus.completed) done++;
  }
  return GoalProgress(done: done, total: total);
}

/// Tasks of [goal] in [tasks], pending first (by due date, undated last),
/// then done (most recent first).
List<TaskEntity> tasksOf(Goal goal, Iterable<TaskEntity> tasks) {
  final mine = tasks.where((t) => t.goalId == goal.id).toList();
  final pending = mine.where((t) => t.status != TaskStatus.completed).toList()
    ..sort((a, b) {
      final ad = a.dueDate;
      final bd = b.dueDate;
      if (ad == null && bd == null) return a.createdAt.compareTo(b.createdAt);
      if (ad == null) return 1;
      if (bd == null) return -1;
      return ad.compareTo(bd);
    });
  final done = mine.where((t) => t.status == TaskStatus.completed).toList()
    ..sort(
      (a, b) => (b.completedAt ?? b.createdAt).compareTo(
        a.completedAt ?? a.createdAt,
      ),
    );
  return [...pending, ...done];
}

/// Active goals for Hoy: nearest due date first, undated after, then oldest.
List<Goal> activeGoals(Iterable<Goal> goals) =>
    goals.where((g) => g.isActive).toList()..sort((a, b) {
      final ad = a.dueDate;
      final bd = b.dueDate;
      if (ad != null && bd != null && ad != bd) return ad.compareTo(bd);
      if (ad != null && bd == null) return -1;
      if (ad == null && bd != null) return 1;
      return a.createdAt.compareTo(b.createdAt);
    });

/// What [goal]'s `completedAt` should become given its [progress]: set on
/// the first moment it is complete, cleared when a task reopens, otherwise
/// unchanged. Returns null when nothing changes.
({DateTime? completedAt})? completionChange(
  Goal goal,
  GoalProgress progress,
  DateTime now,
) {
  if (goal.isArchived) return null;
  if (progress.isComplete && goal.completedAt == null) {
    return (completedAt: now);
  }
  if (!progress.isComplete && goal.completedAt != null) {
    return (completedAt: null);
  }
  return null;
}
