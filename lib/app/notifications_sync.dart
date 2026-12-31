import 'dart:async';

import 'package:injectable/injectable.dart';

import '../features/notifications/data/services/device_notifications.dart';
import '../features/notifications/data/services/local_scheduler.dart';
import '../features/notifications/domain/notification_destination.dart';
import '../features/notifications/domain/services/notification_session.dart';
import '../features/notifications/presentation/cubit/inbox_cubit.dart';
import 'locale/locale_service.dart';
import 'router/notification_router.dart';

/// Wires the phone's notifications to the app: taps open their place, the
/// icon badge follows the inbox, and a new language reaches both the pushes
/// and what is scheduled here.
@lazySingleton
class NotificationsSync {
  NotificationsSync(
    this._device,
    this._scheduler,
    this._session,
    this._inbox,
    this._router,
  );

  final DeviceNotifications _device;
  final LocalScheduler _scheduler;
  final NotificationSession _session;
  final InboxCubit _inbox;
  final NotificationRouter _router;

  bool _started = false;
  int _badge = -1;

  void start() {
    if (_started) return;
    _started = true;
    unawaited(_device.start());
    _device.taps.listen(_onTap);
    _inbox.stream.listen(_onInbox);
    LocaleService.instance.locale.addListener(_onLocale);
  }

  void _onTap(NotificationTap tap) {
    if (tap.notificationId case final id?) {
      unawaited(_inbox.markReadById(id));
    }
    unawaited(
      _router.open(
        NotificationDestination.of(
          tap.type,
          taskId: tap.taskId,
          actorId: tap.actorId,
        ),
      ),
    );
  }

  void _onInbox(InboxState state) {
    if (!state.loaded) {
      // Another account, or none: whatever was shown no longer counts.
      _badge = -1;
      return;
    }
    if (state.unread == _badge) return;
    _badge = state.unread;
    unawaited(_device.setBadge(_badge));
  }

  void _onLocale() {
    unawaited(_device.setUpChannels());
    unawaited(_scheduler.refresh());
    unawaited(_session.begin());
  }
}
