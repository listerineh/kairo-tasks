import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/haptics_service.dart';
import '../../domain/entities/task_draft.dart';
import '../../domain/entities/task_entity.dart';
import '../../domain/quick_dates.dart';
import '../bloc/tasks_bloc.dart';

/// "Darle un día": asks when an undated task should happen (Hoy, Mañana,
/// Este fin de semana or a picked date) and sets it as the due date with
/// no time. Goes through [TaskEdited], so it works offline, and offers an
/// undo.
Future<void> showGiveADay(
  BuildContext context,
  TaskEntity task, {
  DateTime Function()? clock,
}) async {
  final bloc = context.read<TasksBloc>();
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  final now = (clock ?? DateTime.now)();

  final choice = await showCupertinoModalPopup<Object>(
    context: context,
    builder: (sheet) => CupertinoActionSheet(
      title: Text(l10n.giveADay),
      message: Text(task.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      actions: [
        for (final (q, label) in [
          (QuickDate.today, l10n.today),
          (QuickDate.tomorrow, l10n.tomorrow),
          (QuickDate.weekend, l10n.taskFormThisWeekend),
        ])
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(sheet, q),
            child: Text(label),
          ),
        CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheet, _pick),
          child: Text(l10n.pickADate),
        ),
      ],
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.pop(sheet),
        child: Text(l10n.cancel),
      ),
    ),
  );
  if (choice == null || !context.mounted) return;

  final day = choice is QuickDate
      ? quickDate(choice, now)
      : await _pickDay(context, now);
  if (day == null) return;

  bloc.add(TaskEdited(task.id, _draft(task, due: day)));
  final haptics = registeredHaptics;
  if (haptics != null) unawaited(haptics.completed());
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(l10n.gaveADay),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
        persist: false,
        action: SnackBarAction(
          label: l10n.undo,
          onPressed: () => bloc.add(TaskEdited(task.id, _draft(task))),
        ),
      ),
    );
}

/// Marker for "Elegir fecha…" in the action sheet.
const _pick = Object();

TaskDraft _draft(TaskEntity task, {DateTime? due}) => TaskDraft(
  title: task.title,
  description: task.description,
  priority: task.priority,
  startDate: due == null ? task.startDate : null,
  dueDate: due ?? task.dueDate,
);

Future<DateTime?> _pickDay(BuildContext context, DateTime now) async {
  final colors = context.appColors;
  var value = DateTime(now.year, now.month, now.day);
  final picked = await showCupertinoModalPopup<DateTime>(
    context: context,
    builder: (popup) => Container(
      height: 300,
      color: colors.surfaceRaised,
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: CupertinoButton(
                onPressed: () => Navigator.of(popup).pop(value),
                child: Text(
                  context.l10n.taskFormDone,
                  style: TextStyle(
                    color: colors.tint,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            Expanded(
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.date,
                initialDateTime: value,
                minimumDate: DateTime(now.year, now.month, now.day),
                onDateTimeChanged: (v) => value = v,
              ),
            ),
          ],
        ),
      ),
    ),
  );
  return picked == null
      ? null
      : DateTime(picked.year, picked.month, picked.day);
}
