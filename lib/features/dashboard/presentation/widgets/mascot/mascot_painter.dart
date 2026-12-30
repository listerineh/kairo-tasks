import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'mascot_pose.dart';
import 'painter/mascot_body.dart';
import 'painter/mascot_brush.dart';
import 'painter/mascot_head.dart';
import 'painter/mascot_palette.dart';
import 'painter/mascot_tail.dart';

/// Paints Kairo, the chubby and very fluffy calico ("Bolita"), from a
/// [MascotPose]. Drawn in a 200 x 200 box scaled to the canvas; he stands
/// on the ground near its bottom.
class MascotPainter extends CustomPainter {
  const MascotPainter({
    required this.pose,
    this.progress = 0,
    this.lag = Offset.zero,
    this.simple,
  });

  final MascotPose pose;

  /// 0..1 of the day done, lit along the tail.
  final double progress;

  /// How far fur and belly trail behind the current move.
  final Offset lag;

  /// Fewer tufts and thicker features. By default, at 80 pt and below.
  final bool? simple;

  static const box = 200.0;
  static const _center = 87.0;
  static const _ground = 175.0;
  static const _scale = 0.95;
  static const _simpleBelow = 80.0;

  @override
  void paint(Canvas canvas, Size size) {
    final brush = MascotBrush(
      canvas,
      simple: simple ?? size.shortestSide <= _simpleBelow,
      lag: lag,
    );
    final points = bodyPoints(pose, lag);
    canvas
      ..save()
      ..scale(size.width / box, size.height / box)
      ..translate(_center, _ground)
      ..scale(_scale)
      ..translate(pose[MascotPart.shiftX], 0);

    final lift = pose[MascotPart.lift];
    final far = 1 - (lift / 90).clamp(0.0, 0.8);
    brush.oval(
      Offset((points[4].dx + points[8].dx) / 2, 3),
      ((points[4].dx - points[8].dx) / 2 + 6) * far,
      6 * far,
      MascotPalette.shadow,
    );

    canvas.translate(0, -lift);
    final spin = pose[MascotPart.spin];
    if (spin != 0) {
      canvas
        ..translate(0, -56)
        ..rotate(spin)
        ..scale(1 - 0.16 * math.sin(spin / 2))
        ..translate(0, 56);
    }
    final squash = pose[MascotPart.squash];
    canvas
      ..scale(1 + squash * 0.5, 1 - squash)
      ..skew(-pose[MascotPart.lean] * 0.25, 0);

    // The tail passes from behind the body to the front by fading in over
    // itself, never by switching sides.
    final front = pose[MascotPart.tailFront].clamp(0.0, 1.0);
    if (front < 1) paintTail(brush, pose, progress);
    paintHindPaws(brush, pose);
    paintRaisedPaws(brush, pose);
    paintBody(brush, pose, points);
    paintFrontLegs(brush, pose, over: false);
    paintRuff(brush, pose);
    paintHead(brush, pose);
    paintFrontLegs(brush, pose, over: true);
    brush.faded(front, () => paintTail(brush, pose, progress));
    canvas.restore();
  }

  @override
  bool shouldRepaint(MascotPainter old) =>
      old.progress != progress ||
      old.lag != lag ||
      old.simple != simple ||
      old.pose != pose;
}
