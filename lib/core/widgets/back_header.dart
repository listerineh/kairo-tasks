import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';
import '../extensions/context_extensions.dart';
import 'kairo_round_button.dart';

/// The way back and the title of a page under a tab's root, with an optional
/// line [over] the title.
class BackHeader extends StatelessWidget {
  const BackHeader({
    required this.title,
    required this.onBack,
    this.over,
    super.key,
  });

  final String title;
  final String? over;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final type = context.typography;
    return Row(
      children: [
        KairoRoundButton(
          icon: CupertinoIcons.chevron_back,
          label: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: onBack,
        ),
        const SizedBox(width: AppSpacing.spacing12),
        Expanded(
          child: Semantics(
            header: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (over case final text?)
                  Text(
                    text,
                    style: type.footnote.copyWith(
                      color: context.appColors.labelSecondary,
                    ),
                  ),
                Text(title, style: type.title1),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
