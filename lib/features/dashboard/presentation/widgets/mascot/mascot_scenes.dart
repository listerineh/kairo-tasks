import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'mascot_painter.dart';
import 'mascot_pose.dart';

/// Kairo for the social modules (docs/specs/groups-goals/MAP.md § Kairo
/// social). Drawn with the redesign; `feed` and `reactions` place them.
enum MascotScene {
  /// The Muro with nothing in it yet: he looks at an empty frame.
  emptyWall,

  /// A streak milestone: he cannot believe it.
  milestone,
}

class MascotScenePainter extends CustomPainter {
  const MascotScenePainter({
    required this.scene,
    required this.line,
    required this.accent,
  });

  final MascotScene scene;

  /// Color of the drawn lines around him.
  final Color line;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.shortestSide / 200);
    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    switch (scene) {
      case MascotScene.emptyWall:
        final frame = RRect.fromLTRBR(
          104,
          14,
          180,
          74,
          const Radius.circular(12),
        );
        canvas
          ..drawRRect(frame, stroke)
          ..drawLine(const Offset(118, 32), const Offset(166, 32), stroke)
          ..drawLine(const Offset(118, 48), const Offset(148, 48), stroke);
        _cat(
          canvas,
          MascotPose.forPosture(MascotPosture.standing).edit((d) {
            d[MascotPart.turn] = 0.75;
            d[MascotPart.lookX] = 0.9;
            d[MascotPart.lookY] = -0.9;
            d[MascotPart.pitch] = -0.9;
          }),
          const Offset(-6, 38),
          0.82,
        );
      case MascotScene.milestone:
        final rays = Paint()
          ..color = accent
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round;
        const center = Offset(100, 106);
        for (var i = 0; i < 11; i++) {
          final a = math.pi * (1 + i / 10);
          final direction = Offset(math.cos(a), math.sin(a));
          canvas.drawLine(
            center + direction * 84,
            center + direction * (i.isEven ? 98 : 92),
            rays,
          );
        }
        _cat(
          canvas,
          MascotPose.forPosture(MascotPosture.wow),
          const Offset(18, 28),
          0.82,
        );
    }
    canvas.restore();
  }

  void _cat(Canvas canvas, MascotPose pose, Offset at, double scale) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(scale);
    MascotPainter(pose: pose).paint(canvas, const Size.square(200));
    canvas.restore();
  }

  @override
  bool shouldRepaint(MascotScenePainter old) =>
      old.scene != scene || old.line != line || old.accent != accent;
}
