import 'package:flutter/widgets.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_loader.dart';
import '../bloc/feed_bloc.dart' show FeedMore;

/// The next page: on its way, or a retry in its place.
class FeedEnd extends StatelessWidget {
  const FeedEnd({required this.more, required this.onRetry, super.key});

  final FeedMore more;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.spacing12),
    child: Center(
      child: more == FeedMore.failed
          ? Column(
              children: [
                Text(
                  context.l10n.feedMoreFailed,
                  style: context.typography.footnote.copyWith(
                    color: context.appColors.labelSecondary,
                  ),
                ),
                KairoButton(
                  label: context.l10n.tryAgain,
                  variant: KairoButtonVariant.plain,
                  onPressed: onRetry,
                ),
              ],
            )
          : const KairoLoader(),
    ),
  );
}
