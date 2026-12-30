import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/kairo_card.dart';
import '../../../../core/widgets/pressable.dart';
import '../../domain/entities/goal.dart';
import '../../domain/goal_progress.dart';
import 'goal_beads.dart';
import 'goal_due_label.dart';

/// A goal in the list: title, due date, beads and "4 de 7 tareas".
class GoalCard extends StatelessWidget {
  const GoalCard({
    required this.goal,
    required this.progress,
    required this.onTap,
    super.key,
  });

  final Goal goal;
  final GoalProgress progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final type = context.typography;
    final colors = context.appColors;
    return Semantics(
      button: true,
      child: Pressable(
        onPressed: onTap,
        child: KairoCard(
          padding: const EdgeInsets.all(AppSpacing.spacing16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(goal.title, style: type.headline),
              const SizedBox(height: AppSpacing.spacing2),
              GoalDueLabel(goal: goal),
              const SizedBox(height: AppSpacing.spacing12),
              if (progress.total == 0)
                Text(
                  l10n.goalNoTasksYet,
                  style: type.subheadline.copyWith(
                    color: colors.labelSecondary,
                  ),
                )
              else ...[
                GoalBeads(progress: progress, tone: goal.tone),
                const SizedBox(height: AppSpacing.spacing12),
                Text(
                  l10n.goalTasksCount(progress.done, progress.total),
                  style: type.subheadline.copyWith(
                    color: colors.labelSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
