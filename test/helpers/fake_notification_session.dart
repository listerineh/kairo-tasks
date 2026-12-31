import 'package:kairotasks/features/notifications/domain/services/notification_session.dart';

/// Records whether this phone was tied to the account or let go.
class FakeNotificationSession implements NotificationSession {
  int begun = 0;
  int ended = 0;

  @override
  Future<void> begin() async => begun++;

  @override
  Future<void> end() async => ended++;
}
