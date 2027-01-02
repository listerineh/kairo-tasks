import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/grouped_section.dart';
import '../../../../core/widgets/kairo_sheet.dart';
import '../../../../generated/app_localizations.dart';
import '../../domain/entities/profile.dart';
import '../cubit/profile_cubit.dart';

String activityVisibilityLabel(
  AppLocalizations l10n,
  ActivityVisibility value,
) => switch (value) {
  ActivityVisibility.details => l10n.activityDetails,
  ActivityVisibility.counts => l10n.activityCounts,
  ActivityVisibility.none => l10n.activityNone,
};

/// Opens who sees my activity, for the [ProfileCubit] of [context].
void openActivityVisibility(BuildContext context) {
  final cubit = context.read<ProfileCubit>();
  unawaited(
    showKairoSheet<void>(
      context: context,
      builder: (context, controller) => BlocProvider.value(
        value: cubit,
        child: ActivityVisibilitySheet(controller: controller),
      ),
    ),
  );
}

/// What friends receive of my activity; each option shows an example of it.
class ActivityVisibilitySheet extends StatelessWidget {
  const ActivityVisibilitySheet({required this.controller, super.key});

  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<ProfileCubit>();
    return BlocBuilder<ProfileCubit, ProfileState>(
      builder: (context, state) => ListView(
        controller: controller,
        padding: const EdgeInsets.only(
          top: AppSpacing.spacing8,
          bottom: AppSpacing.spacing32,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenMargin,
            ),
            child: Semantics(
              header: true,
              child: Text(
                l10n.activityVisibility,
                style: context.typography.title1,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenMargin,
            ),
            child: Text(
              l10n.activityFriendsOnly,
              style: context.typography.footnote.copyWith(
                color: context.appColors.labelSecondary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.spacing12),
          GroupedSection(
            children: [
              for (final value in ActivityVisibility.values)
                _Option(
                  title: activityVisibilityLabel(l10n, value),
                  hint: switch (value) {
                    ActivityVisibility.details => l10n.activityDetailsHint,
                    ActivityVisibility.counts => l10n.activityCountsHint,
                    ActivityVisibility.none => l10n.activityNoneHint,
                  },
                  example: switch (value) {
                    ActivityVisibility.details => l10n.activityDetailsExample,
                    ActivityVisibility.counts => l10n.activityCountsExample,
                    ActivityVisibility.none => null,
                  },
                  selected: value == state.profile?.activityVisibility,
                  onTap: () => unawaited(cubit.setActivityVisibility(value)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.title,
    required this.hint,
    required this.example,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String hint;
  final String? example;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final type = context.typography;
    final example = this.example;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      // VoiceOver does not announce `checked` on a radio row.
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.spacing16,
            vertical: AppSpacing.spacing12,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                selected
                    ? CupertinoIcons.largecircle_fill_circle
                    : CupertinoIcons.circle,
                size: 24,
                color: selected ? colors.tint : colors.labelTertiary,
              ),
              const SizedBox(width: AppSpacing.spacing12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      title,
                      style: type.headline.copyWith(color: colors.label),
                    ),
                    Text(
                      hint,
                      style: type.footnote.copyWith(
                        color: colors.labelSecondary,
                      ),
                    ),
                    if (example != null)
                      Container(
                        margin: const EdgeInsets.only(top: AppSpacing.spacing8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.spacing12,
                          vertical: AppSpacing.spacing8,
                        ),
                        decoration: BoxDecoration(
                          color: colors.background,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.spacing12,
                          ),
                        ),
                        child: Text(
                          example,
                          style: type.subheadline.copyWith(
                            color: colors.label,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
