import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../features/dashboard/presentation/widgets/mascot/mascot_painter.dart';
import '../../features/dashboard/presentation/widgets/mascot/mascot_pose.dart';

/// One frame of the Ovillo scene: Kairo's pose, how far his batting paw is
/// out, and where the ball of yarn is.
@immutable
class OvilloFrame {
  const OvilloFrame({
    required this.pose,
    required this.bat,
    required this.ballDx,
    required this.ballTurn,
  });

  final MascotPose pose;

  /// 0 = paw down, 1 = paw fully out toward the ball.
  final double bat;

  /// How far the ball has rolled away from Kairo, in the 160 box's units.
  final double ballDx;

  /// Ball rotation in radians.
  final double ballTurn;
}

/// The frame of the Ovillo scene at [t] in [0, 1) of one loop: Kairo bats
/// the ball, it rolls away and back, and his head and eyes follow it. Pure,
/// so tests sample it at fixed points.
OvilloFrame ovilloFrameAt(double t) {
  final p = t - t.floorToDouble();
  final bat = _bump(_window(p, 0.18, 0.46));
  final roll = _roll(p);
  return OvilloFrame(
    pose: MascotPose(
      headTilt: -0.16 * roll,
      pupilX: -0.8 * roll,
      tailAngle: 0.2 + 0.25 * bat,
      mouthCurve: 0.3 + 0.3 * roll,
    ),
    bat: bat,
    ballDx: 18 * roll,
    ballTurn: 2.6 * roll,
  );
}

/// Ball travel: rolls out fast after the paw lands, drifts back slowly.
double _roll(double p) {
  if (p < 0.40) return 0;
  if (p < 0.62) return Curves.easeOutCubic.transform((p - 0.40) / 0.22);
  return 1 - Curves.easeInOutCubic.transform((p - 0.62) / 0.38);
}

/// Progress of [p] through [a, b], clamped to 0..1.
double _window(double p, double a, double b) =>
    ((p - a) / (b - a)).clamp(0.0, 1.0);

/// 0 → 1 → 0 over 0..1, eased at both ends.
double _bump(double x) => math.sin(math.pi * x);

/// The clay of the ball of yarn (the "arcilla" tone of `docs/engineering/design-system.md`).
const yarnColor = Color(0xFFC26A3D);

/// Draws a ball of yarn of [radius] at [center], turned by [turn].
void paintYarn(
  Canvas canvas, {
  required Offset center,
  required double radius,
  required double turn,
  required Color color,
}) {
  canvas
    ..save()
    ..translate(center.dx, center.dy)
    ..rotate(turn)
    ..drawCircle(Offset.zero, radius, Paint()..color = color);
  final strand = Paint()
    ..color = Colors.white.withValues(alpha: 0.6)
    ..style = PaintingStyle.stroke
    ..strokeWidth = radius * 0.15
    ..strokeCap = StrokeCap.round;
  final r = radius;
  canvas
    ..drawPath(
      Path()
        ..moveTo(-0.8 * r, -0.55 * r)
        ..quadraticBezierTo(0, 0, 0.8 * r, -0.45 * r),
      strand,
    )
    ..drawPath(
      Path()
        ..moveTo(-0.9 * r, 0.2 * r)
        ..quadraticBezierTo(0, 0.75 * r, 0.9 * r, 0.25 * r),
      strand,
    )
    ..drawPath(
      Path()
        ..moveTo(-0.45 * r, -0.85 * r)
        ..quadraticBezierTo(0.35 * r, -0.1 * r, 0.2 * r, 0.95 * r),
      strand,
    )
    ..restore();
}

/// Paints the whole Ovillo scene: Kairo from [MascotPainter], his batting
/// paw and the ball. Drawn in a [width] x 160 box scaled to the canvas,
/// with Kairo shifted right to leave room for the ball on his left.
class OvilloScenePainter extends CustomPainter {
  OvilloScenePainter({required this.frame});

  final OvilloFrame frame;

  static const width = 196.0;
  static const _shift = 30.0;
  static const _ballRest = Offset(22, 141);
  static const _ballRadius = 11.0;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = math.min(size.width / width, size.height / 160);
    canvas
      ..save()
      ..translate(
        (size.width - width * unit) / 2,
        (size.height - 160 * unit) / 2,
      )
      ..scale(unit)
      ..save()
      ..translate(_shift, 0);
    MascotPainter(pose: frame.pose).paint(canvas, const Size(160, 160));
    _arm(canvas);
    canvas.restore();

    final ball = _ballRest.translate(_shift - frame.ballDx, 0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(ball.dx, 152),
        width: _ballRadius * 1.8,
        height: 4,
      ),
      Paint()..color = MascotPainter.feature.withValues(alpha: 0.1),
    );
    paintYarn(
      canvas,
      center: ball,
      radius: _ballRadius,
      turn: -frame.ballTurn,
      color: yarnColor,
    );
    canvas.restore();
  }

  /// The paw that swipes at the ball, out from the shoulder to the left.
  void _arm(Canvas canvas) {
    final bat = frame.bat;
    if (bat < 0.05) return;
    const shoulder = Offset(62, 108);
    final paw = Offset.lerp(const Offset(58, 140), const Offset(31, 134), bat)!;
    final arm = Path()
      ..moveTo(shoulder.dx, shoulder.dy)
      ..quadraticBezierTo(
        shoulder.dx - 14 * bat,
        shoulder.dy + 18,
        paw.dx,
        paw.dy,
      );
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    final pad = Rect.fromCenter(center: paw, width: 14, height: 12);
    canvas
      ..drawPath(arm, stroke(MascotPainter.outline, 13))
      ..drawPath(arm, stroke(MascotPainter.fur, 11))
      ..drawOval(pad, Paint()..color = MascotPainter.fur)
      ..drawOval(pad, stroke(MascotPainter.outline, 1.2))
      ..drawOval(
        Rect.fromCenter(
          center: paw - const Offset(1, 0),
          width: 4.8,
          height: 3.6,
        ),
        Paint()..color = MascotPainter.innerEar,
      );
  }

  @override
  bool shouldRepaint(OvilloScenePainter old) => old.frame != frame;
}

/// Paints the inline loader: the ball of yarn alone, bouncing and rolling.
class YarnBouncePainter extends CustomPainter {
  YarnBouncePainter({required this.t, required this.color});

  /// 0..1 of one loop.
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final radius = s * 0.3;
    final hop = math.sin(math.pi * t).abs();
    final center = Offset(
      size.width / 2,
      size.height - radius - s * 0.06 - hop * s * 0.22,
    );
    paintYarn(
      canvas,
      center: center,
      radius: radius,
      turn: t * 2 * math.pi,
      color: color,
    );
  }

  @override
  bool shouldRepaint(YarnBouncePainter old) => old.t != t || old.color != color;
}
