import 'dart:ui';

import 'package:injectable/injectable.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/services/link_sharer.dart';

@LazySingleton(as: LinkSharer)
class SharePlusLinkSharer implements LinkSharer {
  @override
  Future<void> share(String text, {Rect? origin}) async {
    await SharePlus.instance.share(
      ShareParams(text: text, sharePositionOrigin: origin),
    );
  }
}
