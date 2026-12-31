/// Ties this phone to the signed-in person: their pushes and reminders
/// arrive while they are signed in, and stop when they leave.
abstract class NotificationSession {
  /// Someone is signed in: ask for permission (only the first time) and
  /// register this device.
  Future<void> begin();

  /// Called while the session still works, just before signing out.
  Future<void> end();
}
