import 'package:flutter/material.dart';
import 'package:kairotasks/core/extensions/context_extensions.dart';
import 'package:kairotasks/features/dashboard/domain/mascot/mascot_mood.dart';
import 'package:kairotasks/features/dashboard/presentation/widgets/mascot/kairo_mascot.dart';
import 'package:kairotasks/features/dashboard/presentation/widgets/mascot/mascot_behavior.dart';
import 'package:kairotasks/features/dashboard/presentation/widgets/mascot/mascot_painter.dart';
import 'package:kairotasks/features/dashboard/presentation/widgets/mascot/mascot_pose.dart';
import 'package:kairotasks/features/dashboard/presentation/widgets/mascot/mascot_scenes.dart';

import '../helpers/golden.dart';

Widget _cat(MascotPose pose, {double size = 160, double progress = 0.6}) =>
    SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: MascotPainter(pose: pose, progress: progress),
      ),
    );

void main() {
  for (final mood in MascotMood.values) {
    goldenTest(
      'mascot_${mood.name}',
      size: const Size(200, 200),
      // Reduced motion freezes the cat on its mood pose: no breathing or
      // blinks, so the render is deterministic.
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: Scaffold(
          body: Center(
            child: KairoMascot(mood: mood, progress: 0.6, size: 160),
          ),
        ),
      ),
    );
  }

  // Cat things never run under reduced motion, so their peak poses are
  // painted directly.
  for (final behavior in [
    MascotBehavior.stand,
    MascotBehavior.stretch,
    MascotBehavior.groom,
    MascotBehavior.yawn,
    MascotBehavior.knead,
    MascotBehavior.scratch,
    MascotBehavior.chaseTail,
    MascotBehavior.loaf,
    MascotBehavior.belly,
    MascotBehavior.slowBlink,
  ]) {
    goldenTest(
      'mascot_behavior_${behavior.name}',
      size: const Size(200, 200),
      builder: (context) => Scaffold(
        body: Center(
          child: _cat(
            behavior.poseAt(0.44, MascotPose.forMood(MascotMood.idle)),
          ),
        ),
      ),
    );
  }

  goldenTest(
    'mascot_sizes',
    size: const Size(420, 210),
    builder: (context) => Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _cat(MascotPose.forMood(MascotMood.idle), size: 200),
          _cat(MascotPose.forMood(MascotMood.focused), size: 120),
          _cat(MascotPose.forMood(MascotMood.happy), size: 76),
        ],
      ),
    ),
  );

  goldenTest(
    'mascot_social',
    size: const Size(480, 320),
    builder: (context) => Scaffold(
      body: Wrap(
        children: [
          for (final posture in [
            MascotPosture.highFive,
            MascotPosture.purring,
            MascotPosture.wow,
          ])
            _cat(MascotPose.forPosture(posture), progress: 0),
          for (final scene in MascotScene.values)
            SizedBox.square(
              dimension: 160,
              child: CustomPaint(
                painter: MascotScenePainter(
                  scene: scene,
                  line: context.appColors.separator,
                  accent: context.appColors.apricot,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
