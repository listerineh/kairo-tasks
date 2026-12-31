import 'package:injectable/injectable.dart';

import '../../../notifications/data/services/local_scheduler.dart';
import '../../domain/entities/task_entity.dart';
import '../../domain/services/task_reminders.dart';

/// [TaskReminders] backed by the phone's local notifications.
@LazySingleton(as: TaskReminders)
class NotificationTaskReminders implements TaskReminders {
  NotificationTaskReminders(this._scheduler);

  final LocalScheduler _scheduler;

  @override
  Future<void> tasksLoaded(
    List<TaskEntity> tasks, {
    required int streak,
    required bool completedToday,
  }) async {
    await _scheduler.tasksLoaded(tasks);
    await _scheduler.scheduleStreak(days: streak, earnedToday: completedToday);
  }

  @override
  Future<void> taskCreated(TaskEntity task, List<TaskEntity> allTasks) async {
    await _scheduler.scheduleTask(task);
    await _scheduler.scheduleInactivity(allTasks);
  }

  @override
  Future<void> taskUpdated(TaskEntity task) => _scheduler.scheduleTask(task);

  @override
  Future<void> taskCompleted(String taskId) => _scheduler.cancelTask(taskId);

  @override
  Future<void> taskDeleted(String taskId) => _scheduler.cancelTask(taskId);

  // The app celebrates it on screen; only the warning has to go.
  @override
  Future<void> streakExtended(int streak) => _scheduler.streakEarned(streak);
}
