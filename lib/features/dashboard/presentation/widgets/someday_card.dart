import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/kairo_card.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../../core/widgets/priority_badge.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../../../tasks/presentation/widgets/give_a_day_menu.dart';
import '../../../tasks/presentation/widgets/task_feedback.dart';
import '../../../tasks/presentation/widgets/task_form_sheet.dart';
import '../../../tasks/presentation/widgets/task_list_item.dart';

/// "Algún día · N" on Hoy: the undated tasks worth seeing ([tasks], at most
/// three) with a one-tap "Darle un día". The header opens Todas on Sin
/// fecha. Hidden by the page when there are none.
class SomedayCard extends StatelessWidget {
  const SomedayCard({
    required this.count,
    required this.tasks,
    required this.onSeeAll,
    super.key,
  });

  /// Every undated task, not only the ones listed.
  final int count;
  final List<TaskEntity> tasks;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          label: '${l10n.somedayCardTitle(count)}. ${l10n.seeSomeday}',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onSeeAll,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spacing4,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.somedayCardTitle(count),
                        style: context.typography.title2,
                      ),
                    ),
                    Icon(
                      CupertinoIcons.chevron_right,
                      size: 16,
                      color: colors.labelSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.spacing4),
        KairoCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < tasks.length; i++) ...[
                if (i > 0)
                  Divider(height: 1, thickness: 1, color: colors.separator),
                // Same gestures as the task list: swipe right to complete,
                // left for "Darle un día", edit or delete; long press for
                // the menu.
                TaskListItem(
                  key: ValueKey(tasks[i].id),
                  task: tasks[i],
                  now: DateTime.now(),
                  onOpen: () => showTaskDetail(context, tasks[i]),
                  onEdit: () => unawaited(showTaskForm(context, task: tasks[i])),
                  child: _SomedayRow(task: tasks[i]),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SomedayRow extends StatelessWidget {
  const _SomedayRow({required this.task});

  final TaskEntity task;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = context.l10n;
    // Opaque: the swipe actions are painted behind the row.
    return Material(
      color: colors.surface,
      child: InkWell(
      onTap: () => showTaskDetail(context, task),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.spacing16,
          AppSpacing.spacing12,
          AppSpacing.spacing8,
          AppSpacing.spacing12,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.typography.body,
                  ),
                  const SizedBox(height: AppSpacing.spacing4),
                  PriorityBadge(priority: task.priority),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.spacing8),
            Semantics(
              button: true,
              label: '${l10n.giveADay}: ${task.title}',
              excludeSemantics: true,
              child: Tooltip(
                message: l10n.giveADay,
                child: Pressable(
                  onPressed: () => unawaited(showGiveADay(context, task)),
                  child: Container(
                    width: AppSpacing.minTouchTarget,
                    height: AppSpacing.minTouchTarget,
                    decoration: BoxDecoration(
                      color: colors.tintSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      CupertinoIcons.calendar_badge_plus,
                      size: 20,
                      color: colors.tint,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
