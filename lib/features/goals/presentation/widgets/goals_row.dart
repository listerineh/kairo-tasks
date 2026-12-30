import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../../domain/entities/goal.dart';
import '../../domain/goal_progress.dart';
import '../bloc/goals_bloc.dart';
import 'goal_beads.dart';
import 'goal_tone.dart';

/// The active goals Hoy shows (nearest due date first, at most three), read
/// from the app's [GoalsBloc] and rebuilt when it changes; none when there
/// is no bloc above (tests, previews).
List<Goal> goalsForToday(BuildContext context) {
  try {
    final state = BlocProvider.of<GoalsBloc>(context, listen: true).state;
    return activeGoals(state.goals).take(3).toList();
  } on Object {
    return const [];
  }
}

/// "Metas" on Hoy: [goals] as small tone cards and "Ver todas".
class GoalsRow extends StatelessWidget {
  const GoalsRow({
    required this.goals,
    required this.tasks,
    required this.onOpen,
    required this.onSeeAll,
    super.key,
  });

  final List<Goal> goals;
  final List<TaskEntity> tasks;
  final ValueChanged<Goal> onOpen;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spacing4),
          child: Row(
            children: [
              Expanded(
                child: Text(l10n.goalsTitle, style: context.typography.title2),
              ),
              TextButton(onPressed: onSeeAll, child: Text(l10n.seeAll)),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.spacing4),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, goal) in goals.indexed) ...[
                  if (i > 0) const SizedBox(width: AppSpacing.spacing8),
                  _MiniGoal(
                    goal: goal,
                    progress: progressOf(goal, tasks),
                    onTap: () => onOpen(goal),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniGoal extends StatelessWidget {
  const _MiniGoal({
    required this.goal,
    required this.progress,
    required this.onTap,
  });

  final Goal goal;
  final GoalProgress progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = context.goalInk(goal.tone);
    final type = context.typography;
    final l10n = context.l10n;
    return Semantics(
      button: true,
      label:
          '${goal.title}, ${l10n.goalProgress(progress.done, progress.total)}',
      excludeSemantics: true,
      child: Pressable(
        onPressed: onTap,
        child: Container(
          width: 168,
          padding: const EdgeInsets.all(AppSpacing.spacing12 + 2),
          decoration: BoxDecoration(
            color: context.goalFill(goal.tone),
            borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                goal.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: type.headline.copyWith(color: ink),
              ),
              const SizedBox(height: AppSpacing.spacing8),
              if (progress.total > 0)
                GoalBeads(progress: progress, tone: goal.tone, size: 10),
              const Spacer(),
              const SizedBox(height: AppSpacing.spacing8),
              Text(
                progress.total == 0
                    ? l10n.goalNoTasksYet
                    : l10n.goalProgressShort(progress.done, progress.total),
                style: type.footnote.copyWith(color: ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
