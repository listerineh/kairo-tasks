import '../notification_type.dart';

/// Notifications this phone shows by itself.
abstract class LocalNotifier {
  Future<void> schedule({
    required int id,
    required NotificationType type,
    required String title,
    required String body,

    /// Local time.
    required DateTime at,
    String? taskId,

    /// Fire on time even in the phone's power saving.
    bool exact,
  });

  Future<void> cancel(int id);

  Future<void> cancelAll();

  /// The number on the app icon.
  Future<void> setBadge(int count);
}
