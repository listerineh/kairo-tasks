import 'package:flutter/cupertino.dart';

import '../../app/theme/app_spacing.dart';
import '../extensions/context_extensions.dart';
import 'empty_state.dart';

/// What a screen shows when it has nothing cached yet and the server can't
/// be reached. No retry button: the screen reloads when the connection
/// comes back.
class OfflineState extends StatelessWidget {
  const OfflineState({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.screenMargin),
      child: EmptyState(
        icon: CupertinoIcons.wifi_slash,
        title: context.l10n.offlineNothingYet,
      ),
    ),
  );
}
