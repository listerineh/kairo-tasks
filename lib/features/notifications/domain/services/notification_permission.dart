/// Whether the phone lets Kairo notify.
abstract class NotificationPermission {
  Future<bool> granted();

  /// Asks the system; after a first "no" it answers no without asking.
  Future<bool> request();
}
