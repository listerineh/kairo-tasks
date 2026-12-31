import 'package:injectable/injectable.dart';

import '../../notifications/data/services/local_scheduler.dart';
import '../domain/focus_session.dart';

/// [FocusAlarm] over the app's local notifications.
@LazySingleton(as: FocusAlarm)
class NotificationFocusAlarm implements FocusAlarm {
  NotificationFocusAlarm(this._scheduler);

  final LocalScheduler _scheduler;

  @override
  Future<void> schedule({required Duration after, String? taskTitle}) =>
      _scheduler.scheduleFocusEnd(after: after, taskTitle: taskTitle);

  @override
  Future<void> cancel() => _scheduler.cancelFocusEnd();
}
