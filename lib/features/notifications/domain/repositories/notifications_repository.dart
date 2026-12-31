import '../entities/app_notification.dart';
import '../entities/notification_settings.dart';

/// The inbox and the notification settings: shown from the device copy at
/// once, the same on every device, and usable offline.
abstract class NotificationsRepository {
  /// My notifications, newest first. `fresh` is false for the device copy
  /// and true once the server answered. An error means there is no copy and
  /// the server can't be reached; the stream goes on and tries again.
  Stream<({List<AppNotification> items, bool fresh})> watch();

  Future<void> markRead(List<AppNotification> items);

  Stream<NotificationSettings> watchSettings();

  /// The settings as this device knows them (the defaults if never read).
  Future<NotificationSettings> settings();

  Future<void> saveSettings(NotificationSettings settings);
}
