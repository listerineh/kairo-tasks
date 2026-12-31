import 'package:flutter/material.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../app/locale/locale_service.dart';
import '../../../../generated/app_localizations.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../../domain/entities/notification_settings.dart';
import '../../domain/notification_type.dart';
import '../../domain/repositories/notifications_repository.dart';
import '../../domain/services/local_notifier.dart';
import 'streak_reminder_times.dart';

/// Every notification this phone schedules by itself, following the
/// person's settings.
///
/// Quiet hours move the morning summary and "streak lost" to when they end.
/// What the person timed (a task's own dates, a reminder they set, a focus
/// round) keeps its time, and so does the 23:00 streak warning.
@lazySingleton
class LocalScheduler {
  LocalScheduler(
    this._notifier,
    this._repository, {
    @ignoreParam DateTime Function()? clock,
    @ignoreParam AppLocalizations Function()? l10n,
  }) : _now = clock ?? DateTime.now,
       _l10n =
           l10n ??
           (() => lookupAppLocalizations(LocaleService.instance.locale.value));

  final LocalNotifier _notifier;
  final NotificationsRepository _repository;
  final DateTime Function() _now;
  final AppLocalizations Function() _l10n;

  /// Task reminders are a choice of this phone, off until turned on.
  static const _remindersKey = 'task_reminders_enabled';

  // Ids of notifications already scheduled by earlier versions: keep them,
  // or an update leaves duplicates behind.
  static const _startOffset = 100000000;
  static const _dueSoonOffset = 200000000;
  static const _overdueOffset = 300000000;
  static const _urgentOffset = 400000000;
  static const _softOffset = 600000000;
  static const _morningId = 999999998;
  static const _inactivityId = 999999999;
  static const _streakCloseId = 8888;
  static const _streakLostId = 8887;
  static const _focusId = 7777;

  // What was scheduled last, to do it again when a setting changes.
  List<TaskEntity> _tasks = const [];
  ({int days, bool earnedToday})? _streak;

  static int _id(String taskId, int offset) => taskId.hashCode.abs() + offset;

  Future<bool> remindersEnabled() async =>
      (await SharedPreferences.getInstance()).getBool(_remindersKey) ?? false;

  Future<void> setRemindersEnabled({required bool value}) async {
    await (await SharedPreferences.getInstance()).setBool(_remindersKey, value);
    await refresh();
  }

  /// Schedules everything again: a setting or the language changed.
  Future<void> refresh() async {
    final enabled = await remindersEnabled();
    for (final task in _tasks) {
      await cancelTask(task.id);
      if (enabled) await scheduleTask(task);
    }
    await _scheduleMorning();
    await scheduleInactivity(_tasks);
    if (_streak case final s?) {
      await scheduleStreak(days: s.days, earnedToday: s.earnedToday);
    }
  }

  Future<void> tasksLoaded(List<TaskEntity> tasks) async {
    _tasks = tasks;
    await _scheduleMorning();
  }

  // Tasks ---------------------------------------------------------------------

  Future<void> scheduleTask(TaskEntity task) async {
    await cancelTask(task.id);
    if (task.status == TaskStatus.completed) return;
    if (!await remindersEnabled()) return;
    final settings = await _repository.settings();
    if (settings.tasks != NotificationLevel.all) return;

    final l10n = _l10n();
    Future<void> remind(int offset, DateTime at, String body) async {
      if (!at.isAfter(_now())) return;
      await _schedule(
        settings,
        id: _id(task.id, offset),
        type: NotificationType.taskReminder,
        title: task.title,
        body: body,
        at: at,
        taskId: task.id,
      );
    }

    if (task.startDate case final start?) {
      await remind(
        _startOffset,
        start.subtract(const Duration(minutes: 5)),
        l10n.notificationTaskStartsSoon,
      );
    }
    if (task.dueDate case final due?) {
      await remind(
        _dueSoonOffset,
        due.subtract(const Duration(minutes: 15)),
        l10n.notificationTaskDueSoon,
      );
      await remind(_overdueOffset, due, l10n.notificationTaskOverdue);
      if (task.priority == TaskPriority.urgent) {
        await remind(
          _urgentOffset,
          due.subtract(const Duration(hours: 1)),
          l10n.notificationTaskUrgentOneHour,
        );
      }
    }
  }

  Future<void> cancelTask(String taskId) async {
    for (final offset in const [
      _startOffset,
      _dueSoonOffset,
      _overdueOffset,
      _urgentOffset,
    ]) {
      await _notifier.cancel(_id(taskId, offset));
    }
  }

  /// "Remind me in N minutes" from the task's detail: asked for just now,
  /// so no setting stops it.
  Future<void> remindIn(TaskEntity task, Duration delay) async {
    final l10n = _l10n();
    await _notifier.cancel(_id(task.id, _softOffset));
    await _schedule(
      await _repository.settings(),
      id: _id(task.id, _softOffset),
      type: NotificationType.taskReminder,
      title: l10n.softReminderTitle,
      body: l10n.softReminderBody(task.title),
      at: _now().add(delay),
      taskId: task.id,
      exact: true,
    );
  }

  Future<void> _scheduleMorning() async {
    await _notifier.cancel(_morningId);
    final settings = await _repository.settings();
    if (settings.tasks != NotificationLevel.all) return;

    final now = _now();
    var at = DateTime(now.year, now.month, now.day, 8);
    if (!at.isAfter(now)) at = DateTime(now.year, now.month, now.day + 1, 8);

    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    var dueToday = 0;
    var overdue = 0;
    for (final task in _tasks) {
      final due = task.dueDate;
      if (due == null || task.status == TaskStatus.completed) continue;
      if (due.isBefore(today)) {
        overdue++;
      } else if (due.isBefore(tomorrow)) {
        dueToday++;
      }
    }

    final l10n = _l10n();
    await _schedule(
      settings,
      id: _morningId,
      type: NotificationType.morningSummary,
      title: 'Kairo',
      body: switch ((dueToday, overdue)) {
        (0, 0) => l10n.notificationMorningNoPending,
        (_, 0) => l10n.notificationMorningTodayCount(dueToday),
        (0, _) => l10n.notificationMorningOverdueCount(overdue),
        _ => l10n.notificationMorningTodayAndOverdueCount(dueToday, overdue),
      },
      at: settings.afterQuiet(at),
    );
  }

  /// At 20:00, on a day without a new task.
  Future<void> scheduleInactivity(List<TaskEntity> tasks) async {
    await _notifier.cancel(_inactivityId);
    if (!await remindersEnabled()) return;
    final settings = await _repository.settings();
    if (settings.tasks != NotificationLevel.all) return;
    final now = _now();
    final at = DateTime(now.year, now.month, now.day, 20);
    final createdToday = tasks.any((t) {
      final created = t.createdAt.toLocal();
      return DateUtils.isSameDay(created, now);
    });
    // Inside quiet hours it would come the next morning, about yesterday.
    if (createdToday || !at.isAfter(now) || settings.afterQuiet(at) != at) {
      return;
    }
    await _schedule(
      settings,
      id: _inactivityId,
      type: NotificationType.inactivity,
      title: 'Kairo',
      body: _l10n().notificationInactivityBody,
      at: at,
    );
  }

  // Streak ----------------------------------------------------------------------

  Future<void> scheduleStreak({
    required int days,
    required bool earnedToday,
  }) async {
    _streak = (days: days, earnedToday: earnedToday);
    await cancelStreak();
    if (earnedToday || days <= 0) return;
    final settings = await _repository.settings();
    if (settings.streak != NotificationLevel.all) return;

    final l10n = _l10n();
    final times = streakReminderTimes(_now());
    if (times.close case final close?) {
      await _notifier.schedule(
        id: _streakCloseId,
        type: NotificationType.streakClose,
        title: l10n.notificationStreakCloseTitle,
        body: l10n.notificationStreakCloseBody(days),
        // The one exception to quiet hours: useless the next morning.
        at: close,
        exact: true,
      );
    }
    await _notifier.schedule(
      id: _streakLostId,
      type: NotificationType.streakLost,
      title: l10n.notificationStreakLostTitle,
      body: l10n.notificationStreakLostBody(days),
      at: settings.afterQuiet(times.lost),
      exact: true,
    );
  }

  Future<void> cancelStreak() async {
    await _notifier.cancel(_streakCloseId);
    await _notifier.cancel(_streakLostId);
  }

  /// Today is earned: nothing left to warn about.
  Future<void> streakEarned(int days) async {
    _streak = (days: days, earnedToday: true);
    await cancelStreak();
  }

  // Focus -------------------------------------------------------------------------

  Future<void> scheduleFocusEnd({
    required Duration after,
    String? taskTitle,
  }) async {
    await cancelFocusEnd();
    final settings = await _repository.settings();
    if (settings.focus != NotificationLevel.all) return;
    final l10n = _l10n();
    await _schedule(
      settings,
      id: _focusId,
      type: NotificationType.focusEnd,
      title: taskTitle != null
          ? l10n.focusSessionCompleteTitle
          : l10n.focusBreakCompleteTitle,
      // An empty title is a focus session without a task.
      body: taskTitle == null
          ? l10n.focusBreakCompleteBody
          : taskTitle.isEmpty || settings.hideContent
          ? l10n.focusComplete
          : l10n.focusSessionCompleteBody(taskTitle),
      at: _now().add(after),
      exact: true,
      namesTask: false,
    );
  }

  Future<void> cancelFocusEnd() => _notifier.cancel(_focusId);

  /// Signed out: nothing of this account may show on this phone.
  Future<void> forget() async {
    _tasks = const [];
    _streak = null;
    await _notifier.cancelAll();
  }

  Future<void> _schedule(
    NotificationSettings settings, {
    required int id,
    required NotificationType type,
    required String title,
    required String body,
    required DateTime at,
    String? taskId,
    bool exact = false,
    bool namesTask = true,
  }) {
    final hidden = settings.hideContent && namesTask;
    return _notifier.schedule(
      id: id,
      type: type,
      title: hidden ? 'Kairo' : title,
      body: hidden ? _l10n().notifHiddenBody : body,
      at: at,
      taskId: taskId,
      exact: exact,
    );
  }
}
