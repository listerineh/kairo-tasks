import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_motion.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/session/current_user.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/grouped_section.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_card.dart';
import '../../../../core/widgets/kairo_large_title_scaffold.dart';
import '../../../../core/widgets/kairo_loader.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../../../tasks/presentation/bloc/tasks_bloc.dart';
import '../../../tasks/presentation/widgets/task_feedback.dart';
import '../../../tasks/presentation/widgets/task_form_sheet.dart';
import '../../../tasks/presentation/widgets/task_list_item.dart';
import '../../../tasks/presentation/widgets/task_row.dart';
import '../../domain/entities/goal.dart';
import '../../domain/goal_progress.dart';
import '../bloc/goals_bloc.dart';
import '../widgets/add_existing_tasks.dart';
import '../widgets/goal_beads.dart';
import '../widgets/goal_due_label.dart';
import '../widgets/goal_form_sheet.dart';
import '../widgets/goal_tone.dart';

/// One goal: its beads, its tasks (pending first, done folded) and ways to
/// add more.
class GoalPage extends StatefulWidget {
  const GoalPage({required this.goalId, this.currentUserId, super.key});

  final String goalId;

  /// Defaults to the signed-in user (tests pass one).
  final String? currentUserId;

  @override
  State<GoalPage> createState() => _GoalPageState();
}

enum _Menu { edit, archive, delete }

class _GoalPageState extends State<GoalPage> {
  bool _showDone = false;

  String? get _me =>
      widget.currentUserId ??
      (getIt.isRegistered<CurrentUser>() ? getIt<CurrentUser>().id : null);

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<GoalsBloc, GoalsState>(
      builder: (context, goals) => BlocBuilder<TasksBloc, TasksState>(
        builder: (context, tasks) {
          final goal = goals.byId(widget.goalId);
          if (goal == null) {
            return KairoLargeTitleScaffold(
              title: context.l10n.goalsTitle,
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: goals.status == GoalsStatus.loaded
                        ? EmptyState(
                            icon: CupertinoIcons.flag,
                            title: context.l10n.goalGone,
                          )
                        : const KairoLoader(),
                  ),
                ),
              ],
            );
          }
          return _page(context, goal, tasks.tasks);
        },
      ),
    );
  }

  Widget _page(BuildContext context, Goal goal, List<TaskEntity> all) {
    final l10n = context.l10n;
    final list = tasksOf(goal, all);
    final pending = [
      for (final t in list)
        if (t.status != TaskStatus.completed) t,
    ];
    final done = [
      for (final t in list)
        if (t.status == TaskStatus.completed) t,
    ];
    final progress = progressOf(goal, all);
    final now = DateTime.now();

    return KairoLargeTitleScaffold(
      title: goal.title,
      actions: [
        PopupMenuButton<_Menu>(
          tooltip: l10n.goalMore,
          icon: const Icon(CupertinoIcons.ellipsis_circle),
          onSelected: (m) => _onMenu(context, goal, m),
          itemBuilder: (_) => [
            PopupMenuItem(value: _Menu.edit, child: Text(l10n.goalEdit)),
            PopupMenuItem(
              value: _Menu.archive,
              child: Text(
                goal.isArchived ? l10n.goalUnarchive : l10n.goalArchive,
              ),
            ),
            PopupMenuItem(
              value: _Menu.delete,
              child: Text(
                l10n.goalDelete,
                style: TextStyle(color: context.appColors.destructive),
              ),
            ),
          ],
        ),
      ],
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenMargin,
              AppSpacing.spacing8,
              AppSpacing.screenMargin,
              AppSpacing.spacing20,
            ),
            child: _Header(goal: goal, progress: progress),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.spacing16),
            child: pending.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.screenMargin,
                    ),
                    child: Text(
                      progress.total == 0
                          ? l10n.goalEmptyHint
                          : l10n.goalNothingPending,
                      style: context.typography.subheadline.copyWith(
                        color: context.appColors.labelSecondary,
                      ),
                    ),
                  )
                : GroupedSection(
                    header: l10n.goalPendingCount(pending.length),
                    separatorInset: TaskRow.separatorInset,
                    children: _items(context, pending, now),
                  ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenMargin,
            ),
            child: Row(
              children: [
                Expanded(
                  child: KairoButton(
                    label: l10n.goalAddTask,
                    icon: CupertinoIcons.plus,
                    onPressed: () => unawaited(
                      showTaskForm(context, initialGoalId: goal.id),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.spacing8),
                Expanded(
                  child: KairoButton(
                    label: l10n.goalAddExisting,
                    variant: KairoButtonVariant.outline,
                    onPressed: _me == null
                        ? null
                        : () => unawaited(
                            showAddExistingTasks(
                              context,
                              goal: goal,
                              userId: _me!,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (done.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.spacing20),
              child: _doneSection(context, done, now),
            ),
          ),
      ],
    );
  }

  Widget _doneSection(
    BuildContext context,
    List<TaskEntity> done,
    DateTime now,
  ) {
    final motion = context.motion;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenMargin - AppSpacing.spacing8,
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _showDone = !_showDone),
              icon: Icon(
                _showDone
                    ? CupertinoIcons.chevron_up
                    : CupertinoIcons.chevron_down,
                size: 16,
              ),
              label: Text(l10n.goalDoneCount(done.length)),
              style: TextButton.styleFrom(
                foregroundColor: context.appColors.labelSecondary,
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: motion.duration(KairoSpring.smooth),
          curve: motion.curve(KairoSpring.smooth),
          alignment: Alignment.topCenter,
          child: _showDone
              ? GroupedSection(
                  separatorInset: TaskRow.separatorInset,
                  children: _items(context, done, now),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  List<Widget> _items(
    BuildContext context,
    List<TaskEntity> tasks,
    DateTime now,
  ) => [
    for (final task in tasks)
      TaskListItem(
        key: ValueKey(task.id),
        task: task,
        now: now,
        onOpen: () => showTaskDetail(context, task),
        onEdit: () => unawaited(showTaskForm(context, task: task)),
      ),
  ];

  Future<void> _onMenu(BuildContext context, Goal goal, _Menu menu) async {
    final bloc = context.read<GoalsBloc>();
    switch (menu) {
      case _Menu.edit:
        await showGoalForm(context, goal: goal);
      case _Menu.archive:
        bloc.add(GoalArchiveToggled(goal.id, archived: !goal.isArchived));
      case _Menu.delete:
        final l10n = context.l10n;
        final ok = await showCupertinoDialog<bool>(
          context: context,
          builder: (dialog) => CupertinoAlertDialog(
            title: Text(l10n.goalDeleteTitle(goal.title)),
            content: Text(l10n.goalDeleteBody),
            actions: [
              CupertinoDialogAction(
                onPressed: () => Navigator.of(dialog).pop(false),
                child: Text(l10n.cancel),
              ),
              CupertinoDialogAction(
                isDestructiveAction: true,
                onPressed: () => Navigator.of(dialog).pop(true),
                child: Text(l10n.goalDelete),
              ),
            ],
          ),
        );
        if ((ok ?? false) && context.mounted) {
          bloc.add(GoalDeleted(goal.id));
          Navigator.of(context).maybePop();
        }
    }
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.goal, required this.progress});

  final Goal goal;
  final GoalProgress progress;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final type = context.typography;
    final colors = context.appColors;
    return KairoCard(
      style: KairoCardStyle.hero,
      padding: const EdgeInsets.all(AppSpacing.spacing20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spacing8 + 2,
                  vertical: AppSpacing.spacing4,
                ),
                decoration: BoxDecoration(
                  color: context.goalFill(goal.tone),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                ),
                child: Text(
                  goal.isAchieved
                      ? l10n.goalAchievedTag
                      : goal.isArchived
                      ? l10n.goalArchivedTag
                      : l10n.goal,
                  style: type.caption1.copyWith(
                    color: context.goalInk(goal.tone),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.spacing8),
              Flexible(child: GoalDueLabel(goal: goal)),
            ],
          ),
          if (goal.description case final note? when note.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.spacing12),
            Text(
              note,
              style: type.bodyMultiline.copyWith(color: colors.labelSecondary),
            ),
          ],
          const SizedBox(height: AppSpacing.spacing16),
          if (progress.total > 0) ...[
            GoalBeads(progress: progress, tone: goal.tone, size: 26),
            const SizedBox(height: AppSpacing.spacing12),
            Text(
              l10n.goalTasksCount(progress.done, progress.total),
              style: type.headline.copyWith(color: colors.label),
            ),
          ] else
            Text(
              l10n.goalNoTasksYet,
              style: type.subheadline.copyWith(color: colors.labelSecondary),
            ),
        ],
      ),
    );
  }
}
