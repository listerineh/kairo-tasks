import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_motion.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_large_title_scaffold.dart';
import '../../../../core/widgets/kairo_loader.dart';
import '../../../dashboard/domain/mascot/mascot_mood.dart';
import '../../../dashboard/presentation/widgets/mascot/kairo_mascot.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../../../tasks/presentation/bloc/tasks_bloc.dart';
import '../../domain/entities/goal.dart';
import '../../domain/goal_progress.dart';
import '../bloc/goals_bloc.dart';
import '../widgets/goal_card.dart';
import '../widgets/goal_form_sheet.dart';

/// Every goal: active ones as cards, then achieved and archived, folded.
class GoalsPage extends StatefulWidget {
  const GoalsPage({super.key});

  /// Where a goal's page lives.
  static String pathFor(String goalId) => '/dashboard/goals/$goalId';

  @override
  State<GoalsPage> createState() => _GoalsPageState();
}

class _GoalsPageState extends State<GoalsPage> {
  bool _showAchieved = false;
  bool _showArchived = false;

  void _open(BuildContext context, Goal goal) =>
      context.push(GoalsPage.pathFor(goal.id));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocListener<GoalsBloc, GoalsState>(
      // A goal created here opens right away.
      listenWhen: (a, b) =>
          b.lastCreatedId != null && a.lastCreatedId != b.lastCreatedId,
      listener: (context, state) =>
          context.push(GoalsPage.pathFor(state.lastCreatedId!)),
      child: BlocBuilder<GoalsBloc, GoalsState>(
        builder: (context, state) => BlocBuilder<TasksBloc, TasksState>(
          buildWhen: (a, b) => a.tasks != b.tasks,
          builder: (context, tasks) => KairoLargeTitleScaffold(
            title: l10n.goalsTitle,
            actions: [
              IconButton(
                tooltip: l10n.goalNew,
                icon: const Icon(CupertinoIcons.plus),
                onPressed: () => unawaited(showGoalForm(context)),
              ),
            ],
            slivers: _content(context, state, tasks.tasks),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    GoalsState state,
    List<TaskEntity> tasks,
  ) {
    final l10n = context.l10n;
    if (state.status != GoalsStatus.loaded && state.goals.isEmpty) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: KairoLoader()),
        ),
      ];
    }
    final active = activeGoals(state.goals);
    final achieved = [
      for (final g in state.goals)
        if (g.isAchieved && !g.isArchived) g,
    ]..sort((a, b) => b.completedAt!.compareTo(a.completedAt!));
    final archived = [
      for (final g in state.goals)
        if (g.isArchived) g,
    ];
    if (state.goals.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.screenMargin),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ExcludeSemantics(
                    child: KairoMascot(mood: MascotMood.idle, size: 140),
                  ),
                  const SizedBox(height: AppSpacing.spacing16),
                  Text(
                    l10n.goalsEmptyTitle,
                    textAlign: TextAlign.center,
                    style: context.typography.title3,
                  ),
                  const SizedBox(height: AppSpacing.spacing8),
                  Text(
                    l10n.goalsEmptyBody,
                    textAlign: TextAlign.center,
                    style: context.typography.bodyMultiline.copyWith(
                      color: context.appColors.labelSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spacing20),
                  KairoButton(
                    label: l10n.goalNew,
                    icon: CupertinoIcons.plus,
                    onPressed: () => unawaited(showGoalForm(context)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenMargin,
          AppSpacing.spacing8,
          AppSpacing.screenMargin,
          0,
        ),
        sliver: SliverList.separated(
          itemCount: active.length,
          separatorBuilder: (_, _) =>
              const SizedBox(height: AppSpacing.spacing12),
          itemBuilder: (context, i) => GoalCard(
            goal: active[i],
            progress: progressOf(active[i], tasks),
            onTap: () => _open(context, active[i]),
          ),
        ),
      ),
      if (achieved.isNotEmpty)
        _fold(
          context,
          label: l10n.goalsAchievedCount(achieved.length),
          open: _showAchieved,
          onToggle: () => setState(() => _showAchieved = !_showAchieved),
          goals: achieved,
          tasks: tasks,
        ),
      if (archived.isNotEmpty)
        _fold(
          context,
          label: l10n.goalsArchivedCount(archived.length),
          open: _showArchived,
          onToggle: () => setState(() => _showArchived = !_showArchived),
          goals: archived,
          tasks: tasks,
        ),
    ];
  }

  Widget _fold(
    BuildContext context, {
    required String label,
    required bool open,
    required VoidCallback onToggle,
    required List<Goal> goals,
    required List<TaskEntity> tasks,
  }) {
    final motion = context.motion;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenMargin,
        AppSpacing.spacing20,
        AppSpacing.screenMargin,
        0,
      ),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onToggle,
                icon: Icon(
                  open
                      ? CupertinoIcons.chevron_up
                      : CupertinoIcons.chevron_down,
                  size: 16,
                ),
                label: Text(label),
                style: TextButton.styleFrom(
                  foregroundColor: context.appColors.labelSecondary,
                ),
              ),
            ),
            AnimatedSize(
              duration: motion.duration(KairoSpring.smooth),
              curve: motion.curve(KairoSpring.smooth),
              alignment: Alignment.topCenter,
              child: open
                  ? Column(
                      children: [
                        for (final goal in goals)
                          Padding(
                            padding: const EdgeInsets.only(
                              top: AppSpacing.spacing12,
                            ),
                            child: GoalCard(
                              goal: goal,
                              progress: progressOf(goal, tasks),
                              onTap: () => _open(context, goal),
                            ),
                          ),
                      ],
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}
