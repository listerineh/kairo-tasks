import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/grouped_section.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_sheet.dart';
import '../../../tasks/domain/entities/task_draft.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../../../tasks/presentation/bloc/tasks_bloc.dart';
import '../../domain/entities/goal.dart';
import '../../domain/goal_dates.dart';

/// Picks unfinished tasks of mine that have no goal and puts them in
/// [goal]; undated ones take the goal's day.
Future<void> showAddExistingTasks(
  BuildContext context, {
  required Goal goal,
  required String userId,
}) {
  final bloc = context.read<TasksBloc>();
  return showKairoSheet<void>(
    context: context,
    builder: (context, controller) => BlocProvider.value(
      value: bloc,
      child: AddExistingTasks(
        goal: goal,
        userId: userId,
        controller: controller,
      ),
    ),
  );
}

class AddExistingTasks extends StatefulWidget {
  const AddExistingTasks({
    required this.goal,
    required this.userId,
    this.controller,
    super.key,
  });

  final Goal goal;
  final String userId;
  final ScrollController? controller;

  @override
  State<AddExistingTasks> createState() => _AddExistingTasksState();
}

class _AddExistingTasksState extends State<AddExistingTasks> {
  final _picked = <String>{};

  List<TaskEntity> _candidates(List<TaskEntity> tasks) => [
    for (final t in tasks)
      if (t.ownerId == widget.userId &&
          t.goalId == null &&
          t.status != TaskStatus.completed)
        t,
  ];

  void _add(List<TaskEntity> tasks) {
    final bloc = context.read<TasksBloc>();
    for (final task in tasks.where((t) => _picked.contains(t.id))) {
      final due = inheritedDue(widget.goal, task);
      bloc.add(
        TaskEdited(
          task.id,
          TaskDraft(
            title: task.title,
            description: task.description,
            priority: task.priority,
            startDate: task.startDate,
            dueDate: due ?? task.dueDate,
            goal: GoalLink(widget.goal.id),
          ),
        ),
      );
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final type = context.typography;
    final colors = context.appColors;
    final tasks = _candidates(context.watch<TasksBloc>().state.tasks);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.spacing4,
            AppSpacing.screenMargin,
            AppSpacing.spacing8,
          ),
          child: Semantics(
            header: true,
            child: Text(
              l10n.goalAddExisting,
              style: type.headline.copyWith(color: colors.label),
            ),
          ),
        ),
        Expanded(
          child: tasks.isEmpty
              ? Center(
                  child: EmptyState(
                    icon: CupertinoIcons.checkmark_circle,
                    title: l10n.goalNoFreeTasks,
                  ),
                )
              : ListView(
                  controller: widget.controller,
                  children: [
                    GroupedSection(
                      children: [
                        for (final task in tasks)
                          CheckboxListTile(
                            value: _picked.contains(task.id),
                            onChanged: (_) => setState(
                              () => _picked.contains(task.id)
                                  ? _picked.remove(task.id)
                                  : _picked.add(task.id),
                            ),
                            title: Text(
                              task.title,
                              style: type.body.copyWith(color: colors.label),
                            ),
                            controlAffinity: ListTileControlAffinity.leading,
                            activeColor: colors.tint,
                          ),
                      ],
                    ),
                  ],
                ),
        ),
        SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.spacing8,
            AppSpacing.screenMargin,
            AppSpacing.spacing12,
          ),
          child: KairoButton(
            label: _picked.isEmpty
                ? l10n.goalPickTasks
                : l10n.goalAddTasks(_picked.length),
            expand: true,
            onPressed: _picked.isEmpty ? null : () => _add(tasks),
          ),
        ),
      ],
    );
  }
}
