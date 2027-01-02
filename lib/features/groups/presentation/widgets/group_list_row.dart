import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/kairo_card.dart';
import '../../../../core/widgets/pressable.dart';

/// Rows of groups or people in one card.
class GroupListCard extends StatelessWidget {
  const GroupListCard({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => KairoCard(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0)
            Divider(
              height: 1,
              thickness: 1,
              indent: 70,
              color: context.appColors.separator,
            ),
          children[i],
        ],
      ],
    ),
  );
}

/// A picture, a name and what goes with it.
class GroupListRow extends StatelessWidget {
  const GroupListRow({
    required this.leading,
    required this.title,
    this.subtitle,
    this.pill,
    this.action,
    this.onTap,
    super.key,
  });

  final Widget leading;
  final String title;
  final String? subtitle;

  /// Under the name with large text, at the end otherwise.
  final Widget? pill;

  /// A button of its own, at the end. Without it, a row with [onTap] shows a
  /// chevron.
  final Widget? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final type = context.typography;
    final subtitle = this.subtitle;
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final row = Row(
      children: [
        ExcludeSemantics(child: leading),
        const SizedBox(width: AppSpacing.spacing12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: type.headline.copyWith(color: colors.label)),
              if (subtitle != null && subtitle.isNotEmpty)
                Text(
                  subtitle,
                  style: type.footnote.copyWith(color: colors.labelSecondary),
                ),
              if (large && pill != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.spacing4),
                  child: pill,
                ),
            ],
          ),
        ),
        if (!large && pill != null) ...[
          const SizedBox(width: AppSpacing.spacing8),
          pill!,
        ],
        if (onTap != null && action == null) ...[
          const SizedBox(width: AppSpacing.spacing8),
          Icon(
            CupertinoIcons.chevron_forward,
            size: 16,
            color: colors.labelTertiary,
          ),
        ],
      ],
    );
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 62),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: row,
      ),
    );
    return Row(
      children: [
        Expanded(
          child: MergeSemantics(
            child: onTap == null
                ? content
                : Semantics(
                    button: true,
                    child: Pressable(
                      onPressed: onTap,
                      pressedScale: 0.98,
                      child: content,
                    ),
                  ),
          ),
        ),
        if (action != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 10),
            child: action,
          ),
      ],
    );
  }
}
