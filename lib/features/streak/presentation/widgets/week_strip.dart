import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import 'streak_month.dart';

/// Monday to Sunday of this week: earned days filled in apricot with a
/// check, today ringed in pine, days to come dashed.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    required this.week,
    required this.earned,
    required this.today,
    super.key,
  });

  final List<DateTime> week;
  final Set<DateTime> earned;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final labels = mondayFirstNarrowWeekdays(context);
    final dates = MaterialLocalizations.of(context);
    return Row(
      children: [
        for (final (i, day) in week.indexed)
          Expanded(
            child: Semantics(
              label: earned.contains(day)
                  ? context.l10n.streakDaySemantics(
                      dates.formatMediumDate(day),
                      0,
                    )
                  : dates.formatMediumDate(day),
              excludeSemantics: true,
              child: Column(
                children: [
                  Text(
                    labels[i],
                    style: context.typography.caption1.copyWith(
                      color: colors.labelSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spacing8),
                  _Day(earned: earned.contains(day), today: day == today),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.earned, required this.today});

  final bool earned;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    const size = 36.0;
    final ring = today
        ? [
            BoxShadow(color: colors.surface, spreadRadius: 3),
            BoxShadow(color: colors.tint, spreadRadius: 5),
          ]
        : null;
    if (earned) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: colors.apricot,
          shape: BoxShape.circle,
          boxShadow: ring,
        ),
        child: Icon(CupertinoIcons.checkmark_alt, size: 18, color: colors.ink),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.surface,
        border: Border.all(color: colors.separator, width: 2),
        boxShadow: ring,
      ),
    );
  }
}
