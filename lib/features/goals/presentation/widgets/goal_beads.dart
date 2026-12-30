import 'package:flutter/material.dart';

import '../../../../app/theme/app_motion.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../domain/entities/goal.dart';
import '../../domain/goal_progress.dart';
import 'goal_tone.dart';

/// A goal's progress as beads: one per task, filled with the goal's tone
/// when the task is done (the "Cuentas" design). Past [maxBeads] tasks it
/// becomes a bar in the same tone, so a big goal still fits.
class GoalBeads extends StatelessWidget {
  const GoalBeads({
    required this.progress,
    required this.tone,
    this.size = 16,
    this.maxBeads = 30,
    super.key,
  });

  final GoalProgress progress;
  final GoalTone tone;

  /// Bead diameter: 10 on Hoy, 16 in lists, 26 on the goal page.
  final double size;
  final int maxBeads;

  @override
  Widget build(BuildContext context) {
    final dot = toneOf(tone).dot;
    final label = context.l10n.goalProgress(progress.done, progress.total);
    final motion = context.motion;
    final empty = context.appColors.surface;

    final Widget body;
    if (progress.total > maxBeads) {
      body = ClipRRect(
        borderRadius: BorderRadius.circular(size / 2),
        child: SizedBox(
          height: size * 0.6,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: dot.withValues(alpha: 0.18)),
              FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: progress.ratio,
                child: ColoredBox(color: dot),
              ),
            ],
          ),
        ),
      );
    } else {
      final border = size >= 20 ? 3.0 : 2.0;
      body = Wrap(
        spacing: size * 0.4,
        runSpacing: size * 0.4,
        children: [
          for (var i = 0; i < progress.total; i++)
            AnimatedContainer(
              duration: motion.duration(KairoSpring.bouncy),
              curve: motion.curve(KairoSpring.bouncy),
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < progress.done ? dot : empty,
                border: Border.all(color: dot, width: border),
              ),
            ),
        ],
      );
    }
    return Semantics(label: label, excludeSemantics: true, child: body);
  }
}
