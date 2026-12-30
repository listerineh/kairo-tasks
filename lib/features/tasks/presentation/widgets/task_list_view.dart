import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_motion.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/grouped_section.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_loader.dart';
import '../../../../core/widgets/kairo_segmented_control.dart';
import '../../domain/entities/task_entity.dart';
import '../../domain/task_filter.dart';
import '../../domain/task_sections.dart';
import '../bloc/tasks_bloc.dart';
import '../cubit/tasks_view_cubit.dart';
import 'task_feedback.dart';
import 'task_form_sheet.dart';
import 'task_list_item.dart';
import 'task_row.dart';

/// Every task with segments (Todas, Con fecha, Sin fecha, Hechas), search
/// and the priority filter: Planear → Lista. With [searchOnly] it is Buscar:
/// only the search field, focused, and no list until there is a query.
///
/// [view] belongs to the caller, so it can switch the segment from outside
/// (the Algún día button, a link) and keep it while the app is open.
class TaskListView extends StatefulWidget {
  const TaskListView({
    required this.view,
    this.searchOnly = false,
    this.bottomInset = 0,
    super.key,
  });

  final TasksViewCubit view;
  final bool searchOnly;

  /// Space kept clear under the list (the floating tab bar).
  final double bottomInset;

  @override
  State<TaskListView> createState() => _TaskListViewState();
}

class _TaskListViewState extends State<TaskListView> {
  bool _showCompleted = false;
  late final _search = TextEditingController(text: widget.view.state.query);

  TasksViewCubit get _view => widget.view;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _view,
      child: BlocBuilder<TasksViewCubit, TasksViewState>(
        builder: (context, view) => BlocBuilder<TasksBloc, TasksState>(
          builder: (context, state) => CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              if (!widget.searchOnly)
                CupertinoSliverRefreshControl(
                  onRefresh: () => _refresh(context),
                ),
              if (state.tasks.isNotEmpty || widget.searchOnly)
                _controls(context, view, state.filter),
              ..._content(context, state, view),
              SliverToBoxAdapter(child: SizedBox(height: widget.bottomInset)),
            ],
          ),
        ),
      ),
    );
  }

  /// Segments and search, above the list.
  Widget _controls(
    BuildContext context,
    TasksViewState view,
    TasksFilter filter,
  ) {
    final l10n = context.l10n;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenMargin,
          AppSpacing.spacing8,
          AppSpacing.screenMargin,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.searchOnly) ...[
              KairoSegmentedControl<TasksSegment>(
                segments: {
                  TasksSegment.all: l10n.segmentAll,
                  TasksSegment.dated: l10n.segmentDated,
                  TasksSegment.someday: l10n.segmentSomeday,
                  TasksSegment.done: l10n.segmentDone,
                },
                selected: view.segment,
                onChanged: _view.showSegment,
              ),
              const SizedBox(height: AppSpacing.spacing8),
            ],
            Row(
              children: [
                Expanded(
                  child: CupertinoSearchTextField(
                    controller: _search,
                    autofocus: widget.searchOnly,
                    placeholder: l10n.searchTasks,
                    onChanged: _view.search,
                    style: context.typography.body.copyWith(
                      color: context.appColors.label,
                    ),
                  ),
                ),
                if (!widget.searchOnly) _FilterButton(filter: filter),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    TasksState state,
    TasksViewState view,
  ) {
    final l10n = context.l10n;
    if (state.tasks.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: switch (state.status) {
              TasksStatus.initial || TasksStatus.loading => const KairoLoader(),
              TasksStatus.error => EmptyState(
                icon: CupertinoIcons.exclamationmark_triangle,
                title: l10n.tasksLoadError,
                action: KairoButton(
                  label: l10n.tryAgain,
                  variant: KairoButtonVariant.tinted,
                  onPressed: () =>
                      context.read<TasksBloc>().add(const TasksLoadRequested()),
                ),
              ),
              TasksStatus.loaded => EmptyState(
                icon: CupertinoIcons.checkmark_circle,
                title: l10n.emptyAllClear,
                message: l10n.emptyTaskHint,
                action: KairoButton(
                  label: l10n.newTask,
                  icon: CupertinoIcons.plus,
                  variant: KairoButtonVariant.tinted,
                  onPressed: () => _showCreateSheet(context),
                ),
              ),
            },
          ),
        ),
      ];
    }

    if (widget.searchOnly && view.query.trim().isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.screenMargin),
              child: EmptyState(
                icon: CupertinoIcons.search,
                title: l10n.searchHint,
              ),
            ),
          ),
        ),
      ];
    }

    final now = DateTime.now();
    final sections = groupTasks(
      filterTasks(
        state.tasks,
        segment: widget.searchOnly ? TasksSegment.all : view.segment,
        priority: widget.searchOnly ? null : _priority(state.filter),
        query: view.query,
      ),
      now,
    );
    if (sections.isEmpty) {
      final query = view.query.trim();
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.screenMargin),
              child: EmptyState(
                icon: query.isNotEmpty
                    ? CupertinoIcons.search
                    : CupertinoIcons.line_horizontal_3_decrease,
                title: query.isNotEmpty
                    ? l10n.noResultsFor(query)
                    : switch (view.segment) {
                        TasksSegment.all => l10n.emptyAllClear,
                        TasksSegment.dated => l10n.emptyDated,
                        TasksSegment.someday => l10n.emptySomeday,
                        TasksSegment.done => l10n.emptyDone,
                      },
              ),
            ),
          ),
        ),
      ];
    }

    return [
      const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.spacing8)),
      for (final section in sections)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.spacing24),
            // Under Hechas the list is the completed tasks: no fold.
            child:
                section.kind == TaskSectionKind.completed &&
                    view.segment != TasksSegment.done
                ? _completedSection(context, section, now)
                : GroupedSection(
                    header: _title(context, section.kind),
                    separatorInset: TaskRow.separatorInset,
                    children: _items(context, section.tasks, now),
                  ),
          ),
        ),
    ];
  }

  Widget _completedSection(
    BuildContext context,
    TaskSection section,
    DateTime now,
  ) {
    final motion = context.motion;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CompletedHeader(
          count: section.tasks.length,
          expanded: _showCompleted,
          onToggle: () => setState(() => _showCompleted = !_showCompleted),
        ),
        AnimatedSize(
          duration: motion.duration(KairoSpring.smooth),
          curve: motion.curve(KairoSpring.smooth),
          alignment: Alignment.topCenter,
          child: _showCompleted
              ? GroupedSection(
                  separatorInset: TaskRow.separatorInset,
                  children: _items(context, section.tasks, now),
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
        onOpen: () => _showDetail(context, task),
        onEdit: () => _showEditSheet(context, task),
      ),
  ];

  static TaskPriority? _priority(TasksFilter filter) => switch (filter) {
    TasksFilter.urgent => TaskPriority.urgent,
    TasksFilter.high => TaskPriority.high,
    TasksFilter.medium => TaskPriority.medium,
    TasksFilter.low => TaskPriority.low,
    TasksFilter.all || TasksFilter.completed => null,
  };

  String _title(BuildContext context, TaskSectionKind kind) {
    final l10n = context.l10n;
    return switch (kind) {
      TaskSectionKind.overdue => l10n.overdueTasks,
      TaskSectionKind.today => l10n.today,
      TaskSectionKind.upcoming => l10n.sectionUpcoming,
      TaskSectionKind.noDate => l10n.sectionNoDate,
      TaskSectionKind.completed => l10n.completed,
    };
  }

  Future<void> _refresh(BuildContext context) async {
    final bloc = context.read<TasksBloc>()..add(const TasksLoadRequested());
    await bloc.stream.firstWhere((s) => s.status != TasksStatus.loading);
  }

  void _showCreateSheet(BuildContext context) =>
      unawaited(showTaskForm(context));

  void _showDetail(BuildContext context, TaskEntity task) =>
      showTaskDetail(context, task);

  void _showEditSheet(BuildContext context, TaskEntity task) =>
      unawaited(showTaskForm(context, task: task));
}

/// "Completed · 3" with a chevron; tapping shows or hides the section.
class _CompletedHeader extends StatelessWidget {
  const _CompletedHeader({
    required this.count,
    required this.expanded,
    required this.onToggle,
  });

  final int count;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final motion = context.motion;
    final l10n = context.l10n;

    return Semantics(
      button: true,
      expanded: expanded,
      label: expanded ? l10n.hideCompleted : l10n.showCompleted,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onToggle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Row(
              children: [
                Text(
                  '${l10n.completed} · $count',
                  style: context.typography.footnote.copyWith(
                    color: colors.labelSecondary,
                  ),
                ),
                const SizedBox(width: AppSpacing.spacing4),
                AnimatedRotation(
                  turns: expanded ? 0 : -0.25,
                  duration: motion.duration(KairoSpring.snappy),
                  curve: motion.curve(KairoSpring.snappy),
                  child: Icon(
                    CupertinoIcons.chevron_down,
                    size: 13,
                    color: colors.labelSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Priority filter in the navigation bar; filled icon while filtering.
class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.filter});

  final TasksFilter filter;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final active = filter != TasksFilter.all && filter != TasksFilter.completed;
    final options = {
      TasksFilter.all: l10n.all,
      TasksFilter.urgent: l10n.urgent,
      TasksFilter.high: l10n.high,
      TasksFilter.medium: l10n.medium,
      TasksFilter.low: l10n.low,
    };

    return PopupMenuButton<TasksFilter>(
      tooltip: l10n.filterTasks,
      icon: Icon(
        active
            ? CupertinoIcons.line_horizontal_3_decrease_circle_fill
            : CupertinoIcons.line_horizontal_3_decrease_circle,
      ),
      initialValue: filter,
      onSelected: (f) => context.read<TasksBloc>().add(TasksFilterChanged(f)),
      itemBuilder: (_) => [
        for (final entry in options.entries)
          CheckedPopupMenuItem<TasksFilter>(
            value: entry.key,
            checked:
                entry.key == filter ||
                (entry.key == TasksFilter.all && !active),
            child: Text(entry.value),
          ),
      ],
    );
  }
}
