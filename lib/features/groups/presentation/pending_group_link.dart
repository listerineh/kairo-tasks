import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';

import '../domain/entities/group_link.dart';

/// A group link that opened the app, until Amigos shows it. It waits here
/// while the person signs in.
@lazySingleton
class PendingGroupLink extends ValueNotifier<String?> {
  PendingGroupLink() : super(null);

  static const _friends = '/social/friends';

  /// Keeps the link when [uri] is one, and says where to go while one waits:
  /// Amigos, which opens it, and only with a session.
  String? redirect(Uri uri, {required bool signedIn}) {
    if (uri.path.startsWith('${GroupLink.path}/')) {
      value = uri.pathSegments.last;
    }
    if (!signedIn || value == null || uri.path == _friends) return null;
    return _friends;
  }

  /// What came in the link, once.
  String? take() {
    final code = value;
    value = null;
    return code;
  }
}
