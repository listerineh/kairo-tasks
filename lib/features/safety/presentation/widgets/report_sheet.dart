import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/grouped_section.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_sheet.dart';
import '../../../../core/widgets/online_builder.dart';
import '../../domain/entities/report.dart';
import '../../domain/repositories/safety_repository.dart';
import '../cubit/report_cubit.dart';
import 'safety_notice.dart';

/// Opens the report sheet and thanks the person when it is sent. True when
/// they also blocked who made it.
Future<bool> showReportSheet(BuildContext context, ReportTarget target) async {
  final notice = SafetyNotice.of(context);
  final thanks = context.l10n.reportThanks;
  final blocked = await showKairoSheet<bool>(
    context: context,
    detents: const [KairoSheetDetent.large],
    builder: (context, controller) => BlocProvider(
      create: (_) => ReportCubit(getIt<SafetyRepository>(), target),
      child: ReportSheet(controller: controller),
    ),
  );
  if (blocked == null) return false;
  notice.show(thanks, stays: !blocked);
  return blocked;
}

/// Why, and whether to block the person too. The same sheet for an activity,
/// a photo, a profile and a group. Pops with whether the person was blocked.
class ReportSheet extends StatefulWidget {
  const ReportSheet({required this.controller, super.key});

  final ScrollController controller;

  @override
  State<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<ReportSheet> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final cubit = context.read<ReportCubit>();
    final name = cubit.target.personName.isEmpty
        ? l10n.thisPerson
        : cubit.target.personName;

    return BlocConsumer<ReportCubit, ReportState>(
      listenWhen: (a, b) => b.status == ReportStatus.sent,
      listener: (context, state) => Navigator.of(context).pop(state.block),
      builder: (context, state) => ListView(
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
            child: Text(switch (cubit.target.kind) {
              ReportKind.activity => l10n.reportActivityTitle,
              ReportKind.photo => l10n.reportPhotoTitle,
              ReportKind.profile => l10n.reportProfileTitle,
              ReportKind.group => l10n.reportGroupTitle,
            }, style: context.typography.title1.copyWith(color: colors.label)),
          ),
          const SizedBox(height: AppSpacing.spacing4),
          Text(
            l10n.reportHint,
            style: context.typography.footnote.copyWith(
              color: colors.labelSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.spacing16),
          GroupedSection(
            margin: 0,
            children: [
              for (final reason in ReportReason.values)
                _Reason(
                  label: switch (reason) {
                    ReportReason.offensive => l10n.reportOffensive,
                    ReportReason.private => l10n.reportPrivate,
                    ReportReason.spam => l10n.reportSpam,
                    ReportReason.other => l10n.reportOther,
                  },
                  selected: reason == state.reason,
                  onTap: () => cubit.pick(reason),
                ),
            ],
          ),
          if (state.reason == ReportReason.other) ...[
            const SizedBox(height: AppSpacing.spacing12),
            TextField(
              controller: _note,
              maxLength: 500,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              style: context.typography.body,
              decoration: InputDecoration(
                hintText: l10n.reportNoteHint,
                filled: true,
                fillColor: colors.fill,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
          // A group is not anyone's to block.
          if (cubit.target.kind != ReportKind.group) ...[
            const SizedBox(height: AppSpacing.spacing16),
            GroupedSection(
              margin: 0,
              children: [
                GroupedRow(
                  title: l10n.reportAlsoBlock(name),
                  subtitle: l10n.reportAlsoBlockHint,
                  trailing: Semantics(
                    label: l10n.reportAlsoBlock(name),
                    child: CupertinoSwitch(
                      value: state.block,
                      activeTrackColor: colors.tint,
                      onChanged: (v) => cubit.setBlock(value: v),
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (state.status == ReportStatus.failed ||
              state.status == ReportStatus.tooMany) ...[
            const SizedBox(height: AppSpacing.spacing12),
            Semantics(
              liveRegion: true,
              child: Text(
                state.status == ReportStatus.tooMany
                    ? l10n.reportTooMany
                    : l10n.socialActionFailed,
                textAlign: TextAlign.center,
                style: context.typography.subheadline.copyWith(
                  color: colors.destructive,
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.spacing16),
          OnlineBuilder(
            builder: (context, online) => KairoButton(
              label: online ? l10n.reportSend : l10n.needsConnection,
              expand: true,
              loading: state.status == ReportStatus.sending,
              onPressed: online && state.canSend
                  ? () => unawaited(cubit.send(_note.text))
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _Reason extends StatelessWidget {
  const _Reason({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      // VoiceOver does not announce `checked` on a radio row.
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.spacing16,
            vertical: AppSpacing.spacing12,
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? CupertinoIcons.largecircle_fill_circle
                    : CupertinoIcons.circle,
                size: 24,
                color: selected ? colors.tint : colors.labelTertiary,
              ),
              const SizedBox(width: AppSpacing.spacing12),
              Expanded(
                child: Text(
                  label,
                  style: context.typography.body.copyWith(color: colors.label),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
