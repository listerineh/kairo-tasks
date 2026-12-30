import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_sheet.dart';
import '../../../dashboard/domain/mascot/mascot_mood.dart';
import '../../../dashboard/presentation/widgets/mascot/kairo_mascot.dart';
import '../../domain/entities/goal.dart';
import '../../domain/goal_progress.dart';
import 'goal_beads.dart';

/// "¡Meta lograda!": Kairo hops, every bead is filled, a medium haptic.
Future<void> showGoalComplete(
  BuildContext context, {
  required Goal goal,
  required int total,
}) {
  unawaited(registeredHaptics?.celebrated());
  return showKairoSheet<void>(
    context: context,
    detents: const [KairoSheetDetent.medium],
    builder: (context, controller) =>
        GoalComplete(goal: goal, total: total, controller: controller),
  );
}

class GoalComplete extends StatefulWidget {
  const GoalComplete({
    required this.goal,
    required this.total,
    this.controller,
    super.key,
  });

  final Goal goal;
  final int total;
  final ScrollController? controller;

  @override
  State<GoalComplete> createState() => _GoalCompleteState();
}

class _GoalCompleteState extends State<GoalComplete> {
  var _hops = 0;

  @override
  void initState() {
    super.initState();
    // Hop once the sheet has risen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _hops++);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final type = context.typography;
    final colors = context.appColors;
    return ListView(
      controller: widget.controller,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.spacing24,
        AppSpacing.spacing8,
        AppSpacing.spacing24,
        AppSpacing.spacing32,
      ),
      children: [
        Center(
          child: ExcludeSemantics(
            child: KairoMascot(
              mood: MascotMood.happy,
              progress: 1,
              hopTrigger: _hops,
              bigHops: true,
              size: 150,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.spacing12),
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(
            l10n.goalAchieved,
            textAlign: TextAlign.center,
            style: type.title1.copyWith(color: colors.label),
          ),
        ),
        const SizedBox(height: AppSpacing.spacing8),
        Text(
          l10n.goalAchievedBody(widget.goal.title, widget.total),
          textAlign: TextAlign.center,
          style: type.bodyMultiline.copyWith(color: colors.labelSecondary),
        ),
        const SizedBox(height: AppSpacing.spacing20),
        Center(
          child: GoalBeads(
            progress: GoalProgress(done: widget.total, total: widget.total),
            tone: widget.goal.tone,
            size: 20,
          ),
        ),
        const SizedBox(height: AppSpacing.spacing24),
        KairoButton(
          label: l10n.goalAchievedContinue,
          expand: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
