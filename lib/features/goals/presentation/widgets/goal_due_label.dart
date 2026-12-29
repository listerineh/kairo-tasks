import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../domain/entities/goal.dart';

/// "Vence el 30 ene", "Vence en 3 días", "Venció hace 2 días" or "Sin
/// fecha"; overdue in `destructive`.
class GoalDueLabel extends StatelessWidget {
  const GoalDueLabel({required this.goal, this.now, this.style, super.key});

  final Goal goal;
  final DateTime? now;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final due = goal.dueDate;
    final today = DateUtils.dateOnly(now ?? DateTime.now());
    final base = (style ?? context.typography.footnote).copyWith(
      color: colors.labelSecondary,
    );
    if (due == null) return Text(l10n.goalNoDate, style: base);
    final days = DateUtils.dateOnly(due).difference(today).inDays;
    final (text, overdue) = switch (days) {
      < 0 => (l10n.goalOverdue(-days), true),
      0 => (l10n.goalDueToday, false),
      <= 14 => (l10n.goalDueInDays(days), false),
      _ => (
        l10n.goalDueOn(
          MaterialLocalizations.of(context).formatShortMonthDay(due),
        ),
        false,
      ),
    };
    return Text(
      text,
      style: overdue && !goal.isAchieved
          ? base.copyWith(color: colors.destructive)
          : base,
    );
  }
}
