import 'package:equatable/equatable.dart';

/// The link that lets anyone into a group while it lasts.
class GroupLink extends Equatable {
  const GroupLink({required this.code, required this.expiresAt});

  final String code;
  final DateTime expiresAt;

  Uri get uri => Uri.https(host, '$path/$code');

  static const host = 'listerineh.dev';
  static const path = '/kairo/g';

  static final _inText = RegExp('$path/([0-9a-f]{32})(?![0-9a-f])');
  static final _alone = RegExp(r'^[0-9a-f]{32}$');

  /// The code in what someone pasted: the link, a whole message with it, or
  /// the code alone. Null when there is none.
  static String? codeIn(String text) {
    final clean = text.trim();
    return _inText.firstMatch(clean)?.group(1) ??
        (_alone.hasMatch(clean) ? clean : null);
  }

  @override
  List<Object?> get props => [code, expiresAt];
}
