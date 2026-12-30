import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_motion.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_chip.dart';
import '../../../../core/widgets/kairo_sheet.dart';
import '../../../dashboard/domain/mascot/mascot_mood.dart';
import '../../../dashboard/presentation/widgets/mascot/kairo_mascot.dart';
import '../../../tasks/domain/entities/task_draft.dart';
import '../../../tasks/presentation/bloc/tasks_bloc.dart';
import '../../domain/entities/goal.dart';
import '../../domain/goal_dates.dart';
import '../bloc/goals_bloc.dart';
import 'goal_tone.dart';

/// Opens the goal form: a new goal, or [goal] to edit it. Changing an
/// edited goal's date moves the tasks that followed it ([redate]).
Future<void> showGoalForm(BuildContext context, {Goal? goal}) {
  final goals = context.read<GoalsBloc>();
  final tasks = context.read<TasksBloc>();
  return showKairoSheet<void>(
    context: context,
    detents: const [KairoSheetDetent.large],
    builder: (context, controller) => MultiBlocProvider(
      providers: [
        BlocProvider.value(value: goals),
        BlocProvider.value(value: tasks),
      ],
      child: GoalFormSheet(goal: goal, scrollController: controller),
    ),
  );
}

/// Title, note, an optional date and a tone.
class GoalFormSheet extends StatefulWidget {
  const GoalFormSheet({this.goal, this.scrollController, this.now, super.key});

  final Goal? goal;
  final ScrollController? scrollController;
  final DateTime? now;

  static const saveKey = ValueKey('goal-form-save');

  @override
  State<GoalFormSheet> createState() => _GoalFormSheetState();
}

enum _QuickGoalDate { week, month, quarter }

class _GoalFormSheetState extends State<GoalFormSheet> {
  late final TextEditingController _title;
  late final TextEditingController _notes;
  DateTime? _due;
  late GoalTone _tone;

  bool get _editing => widget.goal != null;
  bool get _valid => _title.text.trim().isNotEmpty;
  DateTime get _today => DateUtils.dateOnly(widget.now ?? DateTime.now());

  @override
  void initState() {
    super.initState();
    final goal = widget.goal;
    _title = TextEditingController(text: goal?.title ?? '')
      ..addListener(() => setState(() {}));
    _notes = TextEditingController(text: goal?.description ?? '');
    _due = goal?.dueDate;
    _tone = goal?.tone ?? GoalTone.sage;
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  DateTime _quick(_QuickGoalDate q) => switch (q) {
    _QuickGoalDate.week => _today.add(const Duration(days: 7)),
    _QuickGoalDate.month => DateTime(_today.year, _today.month + 1, _today.day),
    _QuickGoalDate.quarter => DateTime(
      _today.year,
      _today.month + 3,
      _today.day,
    ),
  };

  void _save() {
    if (!_valid) return;
    final notes = _notes.text.trim();
    final draft = GoalDraft(
      title: _title.text.trim(),
      description: notes.isEmpty ? null : notes,
      dueDate: _due,
      tone: _tone,
    );
    final bloc = context.read<GoalsBloc>();
    final goal = widget.goal;
    if (goal == null) {
      bloc.add(GoalCreateRequested(draft));
    } else {
      bloc.add(GoalEdited(goal.id, draft));
      _moveTasks(goal);
    }
    Navigator.of(context).pop();
  }

  /// Tasks that followed the old date follow the new one.
  void _moveTasks(Goal goal) {
    final tasksBloc = context.read<TasksBloc>();
    final tasks = tasksBloc.state.tasks;
    final moved = redate(goal, tasks, from: goal.dueDate, to: _due);
    for (final task in tasks) {
      final day = moved[task.id];
      if (day == null) continue;
      tasksBloc.add(
        TaskEdited(
          task.id,
          TaskDraft(
            title: task.title,
            description: task.description,
            priority: task.priority,
            dueDate: day,
          ),
        ),
      );
    }
  }

  Future<void> _pickDay() async {
    var value = _due ?? _quick(_QuickGoalDate.month);
    final colors = context.appColors;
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
                  minimumDate: _today,
                  initialDateTime: value.isBefore(_today) ? _today : value,
                  onDateTimeChanged: (v) => value = v,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) setState(() => _due = DateUtils.dateOnly(picked));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final colors = context.appColors;
    final type = context.typography;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spacing4),
          child: Row(
            children: [
              CupertinoButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  l10n.cancel,
                  style: type.body.copyWith(color: colors.labelSecondary),
                ),
              ),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    _editing ? l10n.goalEdit : l10n.goalNew,
                    textAlign: TextAlign.center,
                    style: type.headline.copyWith(color: colors.label),
                  ),
                ),
              ),
              const SizedBox(width: 88),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            controller: widget.scrollController,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenMargin,
              AppSpacing.spacing8,
              AppSpacing.screenMargin,
              AppSpacing.spacing24,
            ),
            children: [
              _text(context),
              const SizedBox(height: AppSpacing.spacing20),
              _label(context, l10n.goalDueLabel),
              _dates(context),
              const SizedBox(height: AppSpacing.spacing20),
              _label(context, l10n.goalTone),
              _tones(context),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.spacing8,
            AppSpacing.screenMargin,
            (keyboard > 0 ? keyboard : media.viewPadding.bottom) +
                AppSpacing.spacing12,
          ),
          child: KairoButton(
            key: GoalFormSheet.saveKey,
            label: _valid
                ? (_editing ? l10n.taskFormSave : l10n.goalCreate)
                : l10n.goalNeedsTitle,
            expand: true,
            onPressed: _valid ? _save : null,
          ),
        ),
      ],
    );
  }

  Widget _label(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(
      left: AppSpacing.spacing4,
      bottom: AppSpacing.spacing8,
    ),
    child: Text(
      text,
      style: context.typography.footnote.copyWith(
        color: context.appColors.labelSecondary,
      ),
    ),
  );

  Widget _text(BuildContext context) {
    final colors = context.appColors;
    final type = context.typography;
    final motion = context.motion;
    InputDecoration plain(String hint, TextStyle style) => InputDecoration(
      hintText: hint,
      hintStyle: style.copyWith(color: colors.labelTertiary),
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      filled: false,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(vertical: 10),
    );
    final titleStyle = type.title3.copyWith(color: colors.label);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _title,
                autofocus: !_editing,
                maxLength: 80,
                buildCounter: (
                  _, {
                  required currentLength,
                  required isFocused,
                  maxLength,
                }) => null,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
                style: titleStyle,
                decoration: plain(context.l10n.goalTitleHint, titleStyle),
              ),
            ),
            ExcludeSemantics(
              child: ClipRect(
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: 0.58,
                  child: KairoMascot(
                    mood: _valid ? MascotMood.happy : MascotMood.idle,
                    size: 76,
                  ),
                ),
              ),
            ),
          ],
        ),
        AnimatedContainer(
          duration: motion.duration(KairoSpring.smooth),
          height: 2,
          color: _valid ? colors.tint : colors.separator,
        ),
        TextField(
          controller: _notes,
          minLines: 1,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          style: type.subheadline.copyWith(color: colors.label),
          decoration: plain(context.l10n.goalNoteHint, type.subheadline),
        ),
      ],
    );
  }

  Widget _dates(BuildContext context) {
    final l10n = context.l10n;
    final quick = {
      _QuickGoalDate.week: l10n.goalInAWeek,
      _QuickGoalDate.month: l10n.goalInAMonth,
      _QuickGoalDate.quarter: l10n.goalInThreeMonths,
    };
    final matched = quick.keys.where((q) => _quick(q) == _due).firstOrNull;
    final custom = _due != null && matched == null;
    return Wrap(
      spacing: AppSpacing.spacing8,
      runSpacing: AppSpacing.spacing8,
      children: [
        KairoChip(
          label: l10n.goalNoDate,
          selected: _due == null,
          onSelected: () => setState(() => _due = null),
        ),
        for (final e in quick.entries)
          KairoChip(
            label: e.value,
            selected: matched == e.key,
            onSelected: () => setState(() => _due = _quick(e.key)),
          ),
        KairoChip(
          label: custom
              ? MaterialLocalizations.of(context).formatMediumDate(_due!)
              : l10n.pickADate,
          selected: custom,
          leading: Icon(
            CupertinoIcons.calendar,
            size: 16,
            color: KairoChip.foreground(context, selected: custom),
          ),
          onSelected: _pickDay,
        ),
      ],
    );
  }

  Widget _tones(BuildContext context) {
    final l10n = context.l10n;
    final names = {
      GoalTone.sage: l10n.toneSage,
      GoalTone.blue: l10n.toneBlue,
      GoalTone.clay: l10n.toneClay,
      GoalTone.iris: l10n.toneIris,
      GoalTone.sand: l10n.toneSand,
    };
    return Wrap(
      spacing: AppSpacing.spacing8,
      runSpacing: AppSpacing.spacing8,
      children: [
        for (final e in names.entries)
          KairoChip(
            label: e.value,
            selected: _tone == e.key,
            leading: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: toneOf(e.key).dot,
                shape: BoxShape.circle,
                border: _tone == e.key
                    ? Border.all(
                        color: KairoChip.foreground(context, selected: true),
                        width: 2,
                      )
                    : null,
              ),
            ),
            onSelected: () => setState(() => _tone = e.key),
          ),
      ],
    );
  }
}
