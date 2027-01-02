import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_sheet.dart';
import '../../../../core/widgets/online_builder.dart';
import '../../../goals/domain/entities/goal.dart';
import '../../../goals/presentation/widgets/goal_tone.dart';
import '../../domain/entities/group.dart';
import '../group_copy.dart';
import 'group_avatar.dart';

/// Opens the name and the tone: of a new group, or of [group] to change
/// them. [save] does the work and answers with what went wrong, or null;
/// then the sheet closes. True when it was saved.
Future<bool> showGroupForm(
  BuildContext context, {
  required Future<Failure?> Function(String name, GoalTone tone) save,
  Group? group,
}) async =>
    await showKairoSheet<bool>(
      context: context,
      detents: const [KairoSheetDetent.large],
      builder: (context, controller) =>
          GroupFormSheet(controller: controller, save: save, group: group),
    ) ??
    false;

class GroupFormSheet extends StatefulWidget {
  const GroupFormSheet({
    required this.controller,
    required this.save,
    this.group,
    super.key,
  });

  final ScrollController controller;
  final Future<Failure?> Function(String name, GoalTone tone) save;
  final Group? group;

  @override
  State<GroupFormSheet> createState() => _GroupFormSheetState();
}

class _GroupFormSheetState extends State<GroupFormSheet> {
  late final _name = TextEditingController(text: widget.group?.name);
  late GoalTone _tone = widget.group?.tone ?? GoalTone.sage;
  bool _saving = false;
  Failure? _failure;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty || _saving) return;
    setState(() {
      _saving = true;
      _failure = null;
    });
    final failure = await widget.save(name, _tone);
    if (!mounted) return;
    if (failure == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = false;
        _failure = failure;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final type = context.typography;
    final name = _name.text.trim();
    final quiet = type.subheadline.copyWith(color: colors.labelSecondary);
    return ListView(
      controller: widget.controller,
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenMargin,
        AppSpacing.spacing8,
        AppSpacing.screenMargin,
        AppSpacing.spacing32 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      children: [
        Semantics(
          header: true,
          child: Text(
            widget.group == null ? l10n.groupNew : l10n.groupEdit,
            style: type.title1.copyWith(color: colors.label),
          ),
        ),
        const SizedBox(height: AppSpacing.spacing16),
        Row(
          children: [
            GroupAvatar(name: name, tone: _tone, size: 56),
            const SizedBox(width: AppSpacing.spacing12),
            Expanded(
              child: TextField(
                controller: _name,
                autofocus: widget.group == null,
                maxLength: Group.maxName,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                style: type.headline.copyWith(color: colors.label),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => unawaited(_save()),
                decoration: InputDecoration(
                  hintText: l10n.groupNameHint,
                  counterText: '',
                  filled: true,
                  fillColor: colors.surfaceRaised,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.spacing20),
        Text(l10n.goalTone, style: quiet),
        const SizedBox(height: AppSpacing.spacing8),
        _Tones(selected: _tone, onPick: (tone) => setState(() => _tone = tone)),
        if (widget.group == null) ...[
          const SizedBox(height: AppSpacing.spacing20),
          Text(l10n.groupNewHint(Group.maxPeople - 1), style: quiet),
        ],
        if (_failure case final failure?) ...[
          const SizedBox(height: AppSpacing.spacing12),
          Semantics(
            liveRegion: true,
            child: Text(
              groupFailureText(l10n, failure),
              style: type.subheadline.copyWith(color: colors.destructive),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.spacing20),
        OnlineBuilder(
          builder: (context, online) => KairoButton(
            label: !online
                ? l10n.needsConnection
                : widget.group == null
                ? l10n.groupCreate
                : l10n.taskFormSave,
            expand: true,
            loading: _saving,
            onPressed: online && name.isNotEmpty
                ? () => unawaited(_save())
                : null,
          ),
        ),
      ],
    );
  }
}

class _Tones extends StatelessWidget {
  const _Tones({required this.selected, required this.onPick});

  final GoalTone selected;
  final ValueChanged<GoalTone> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final names = {
      GoalTone.sage: l10n.toneSage,
      GoalTone.blue: l10n.toneBlue,
      GoalTone.clay: l10n.toneClay,
      GoalTone.iris: l10n.toneIris,
      GoalTone.sand: l10n.toneSand,
    };
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final MapEntry(key: tone, value: name) in names.entries)
          Semantics(
            button: true,
            inMutuallyExclusiveGroup: true,
            selected: tone == selected,
            label: name,
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onPick(tone),
              child: SizedBox.square(
                dimension: 56,
                child: Center(child: _dot(context, tone)),
              ),
            ),
          ),
      ],
    );
  }

  Widget _dot(BuildContext context, GoalTone tone) => Container(
    width: 46,
    height: 46,
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(
        width: 2,
        color: tone == selected ? context.appColors.label : Colors.transparent,
      ),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: context.goalFill(tone),
        shape: BoxShape.circle,
      ),
      child: tone == selected
          ? Icon(
              CupertinoIcons.checkmark_alt,
              size: 20,
              color: context.goalInk(tone),
            )
          : null,
    ),
  );
}
