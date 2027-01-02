import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../goals/domain/entities/goal.dart';
import '../../../goals/presentation/widgets/goal_tone.dart';

/// The picture of a group: its initial on its tone. The name is always next
/// to it, so a screen reader skips it.
class GroupAvatar extends StatelessWidget {
  const GroupAvatar({
    required this.name,
    required this.tone,
    this.size = 44,
    super.key,
  });

  final String name;
  final GoalTone tone;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.goalFill(tone),
        borderRadius: BorderRadius.circular(size * 0.31),
      ),
      child: Text(
        name.trim().characters.take(1).toString().toUpperCase(),
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: context.goalInk(tone),
          fontSize: size * 0.4,
          height: 1,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );
}

/// A short word on a tone: a role, or "Invitado".
class GroupPill extends StatelessWidget {
  const GroupPill({required this.label, this.tone, super.key});

  final String label;

  /// Null for the quiet gray one.
  final GoalTone? tone;

  @override
  Widget build(BuildContext context) {
    final tone = this.tone;
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        color: tone == null ? colors.fill : context.goalFill(tone),
        shape: const StadiumBorder(),
      ),
      child: Text(
        label,
        style: context.typography.footnote.copyWith(
          color: tone == null ? colors.labelSecondary : context.goalInk(tone),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
