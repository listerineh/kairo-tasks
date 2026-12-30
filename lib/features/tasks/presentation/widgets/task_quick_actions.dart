import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/session/current_user.dart';
import '../../../../core/widgets/kairo_loader.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../photos/presentation/cubit/photos_cubit.dart';
import '../../../photos/presentation/widgets/complete_with_photo.dart';
import '../../../photos/presentation/widgets/task_photo_thumb.dart';
import '../../domain/entities/task_entity.dart';
import '../bloc/tasks_bloc.dart';
import 'give_a_day_menu.dart';

/// Round actions under the title of the task detail: complete (or reopen),
/// complete with a photo and, for an undated task, "Darle un día". The
/// title keeps its full width above them.
class TaskQuickActions extends StatelessWidget {
  const TaskQuickActions({required this.task, super.key});

  final TaskEntity task;

  bool get _done => task.status == TaskStatus.completed;

  bool _canPhoto(BuildContext context) =>
      !_done &&
      maybePhotosCubit(context) != null &&
      task.ownerId == getIt<CurrentUser>().id;

  bool get _undated => !_done && task.dueDate == null && task.startDate == null;

  /// Closes the sheet, then offers undo where the list shows it.
  void _toggle(BuildContext context) {
    final bloc = context.read<TasksBloc>()..add(TaskStatusToggled(task.id));
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = context.l10n;
    Navigator.of(context).maybePop();
    if (_done || messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.taskCompletedMessage),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
          persist: false,
          action: SnackBarAction(
            label: l10n.undo,
            onPressed: () => bloc.add(TaskStatusToggled(task.id)),
          ),
        ),
      );
  }

  void _photo(BuildContext context) => unawaited(
    takeTaskPhoto(
      context,
      task.id,
      onSaved: () {
        if (context.mounted) _toggle(context);
      },
    ),
  );

  void _giveADay(BuildContext context) {
    // The detail closes so the day picker is not stacked over it.
    final root = Navigator.of(context, rootNavigator: true).context;
    Navigator.of(context).maybePop();
    unawaited(showGiveADay(root, task));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final photo = _canPhoto(context);
    return Row(
      children: [
        Expanded(
          child: _RoundAction(
            icon: _done
                ? CupertinoIcons.arrow_uturn_left
                : CupertinoIcons.checkmark,
            label: _done ? l10n.taskActionReopen : l10n.taskActionComplete,
            primary: true,
            onPressed: () => _toggle(context),
          ),
        ),
        if (photo)
          Expanded(
            child: BlocBuilder<PhotosCubit, PhotosState>(
              buildWhen: (a, b) =>
                  (a.busyTaskId == task.id) != (b.busyTaskId == task.id),
              builder: (context, state) {
                final busy = state.busyTaskId == task.id;
                return _RoundAction(
                  icon: CupertinoIcons.camera,
                  label: busy ? l10n.photoSaving : l10n.taskActionPhoto,
                  busy: busy,
                  onPressed: busy ? null : () => _photo(context),
                );
              },
            ),
          ),
        if (_undated)
          Expanded(
            child: _RoundAction(
              icon: CupertinoIcons.calendar_badge_plus,
              label: l10n.giveADay,
              onPressed: () => _giveADay(context),
            ),
          ),
      ],
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.primary = false,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final background = primary ? colors.tint : colors.tintSoft;
    final foreground = primary ? colors.onTint : colors.tint;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onPressed: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.spacing4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: background,
                  shape: BoxShape.circle,
                ),
                child: busy
                    ? KairoLoader.inline(size: 22, color: foreground)
                    : Icon(icon, size: 24, color: foreground),
              ),
              const SizedBox(height: AppSpacing.spacing8),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: context.typography.footnote.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.label,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
