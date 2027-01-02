import 'dart:ui';

/// The system's share sheet.
// A class, so tests can stand in for the system.
// ignore: one_member_abstracts
abstract class LinkSharer {
  /// [origin] is the button it comes out of, for the iPad.
  Future<void> share(String text, {Rect? origin});
}
