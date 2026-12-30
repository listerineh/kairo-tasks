import 'dart:math' as math;
import 'dart:ui';

import '../mascot_pose.dart';
import 'fur.dart';
import 'mascot_brush.dart';
import 'mascot_palette.dart';

const _build = 1.32;

/// The body's 12 points, with the belly trailing the move: his weight.
List<Offset> bodyPoints(MascotPose pose, Offset lag) => [
  for (var i = 0; i < MascotPart.bodyPoints; i++)
    Offset(
          pose.values[MascotPart.body(i)],
          pose.values[MascotPart.body(i) + 1],
        ) +
        (const {3, 4, 8, 9}.contains(i)
            ? Offset(lag.dx * 0.5, lag.dy * 0.35)
            : Offset.zero),
];

void paintHindPaws(MascotBrush brush, MascotPose pose) {
  final size = pose[MascotPart.hindPaws];
  final x = pose[MascotPart.hindX];
  // Legs only show when the body leaves the ground.
  final legs = ((-pose[MascotPart.body6Y] - 2) / 14).clamp(0.0, 1.0);
  for (final side in const [1.0, -1.0]) {
    if (legs > 0) {
      final leg = Path()
        ..moveTo(x * side * 0.9, pose[MascotPart.body4Y])
        ..lineTo(x * side, -5);
      brush.canvas
        ..drawPath(leg, brush.line(17 * legs + 1.8, 0.75))
        ..drawPath(leg, brush.stroke(MascotPalette.fur, 17 * legs));
    }
    paintPaw(brush, Offset(x * side, 2), 0.95 * size, wide: 1.45);
  }
}

void paintBody(MascotBrush brush, MascotPose pose, List<Offset> points) {
  final canvas = brush.canvas;
  final top = pose[MascotPart.body0Y];
  final middle = (points[4].dx + points[8].dx) / 2;
  final span = (points[4].dx - points[8].dx) / 2;
  final path = furPath(
    smoothCurve(points),
    tufts: brush.simple ? 30 : 52,
    length: (f) =>
        (f > 0.12 && f < 0.88 ? 6.2 : 2.5) *
        brush.tuft *
        // Short underneath, where he sits.
        (f > 0.34 && f < 0.66 ? 0.25 : 1),
    flow: const Offset(0, 0.55),
    lag: brush.lag,
    seed: 3,
  );
  brush.fill(path, MascotPalette.fur);
  canvas
    ..save()
    ..clipPath(path);
  brush.shade(
    const Rect.fromLTRB(-130, -150, 130, 20),
    Offset(middle, top * 0.35),
    math.max(span, -top * 0.62) * 1.15,
    0.36,
  );
  void patch(int i, double pull, Size r, Color color, Color hairs, double s) {
    final center = Offset(
      mix(points[i].dx, middle, pull),
      mix(points[i].dy, top / 2, pull),
    );
    brush
      ..patch(
        blob(center, r.width * _build, r.height, seed: s),
        color: color,
        seed: s,
      )
      ..strands(center, r * 1.2, hairs, s);
  }

  patch(
    9,
    0.05,
    const Size(21, 27),
    MascotPalette.orange,
    MascotPalette.orangeStrand,
    5,
  );
  patch(
    4,
    0.12,
    const Size(20, 21),
    MascotPalette.black,
    MascotPalette.blackStrand,
    17,
  );
  patch(
    2,
    0.1,
    const Size(13, 12),
    MascotPalette.orange,
    MascotPalette.orangeStrand,
    29,
  );
  canvas
    ..restore()
    ..drawPath(path, brush.line(1, 0.6));
}

/// On his back, all four paws peek over the belly from behind it.
void paintRaisedPaws(MascotBrush brush, MascotPose pose) {
  final rolled = pose[MascotPart.rolled].clamp(0.0, 1.0);
  brush.faded(rolled, () {
    for (final (x, y) in const [(78.0, -57.0), (58.0, -63.0)]) {
      final foot = Offset(x, y * rolled);
      final leg = Path()
        ..moveTo(x - 6, -26)
        ..lineTo(foot.dx, foot.dy);
      brush.canvas
        ..drawPath(leg, brush.line(19.8, 0.75))
        ..drawPath(leg, brush.stroke(MascotPalette.fur, 18));
      paintPaw(brush, foot, 1.1, palm: rolled);
    }
    for (final (x, y, side) in _frontPaws(pose)) {
      _frontLeg(brush, pose, x, y, side);
    }
  });
}

/// Both front legs. A paw raised to the face passes in front of it and one
/// raised beside it goes behind, so each leg is drawn behind the head and
/// again over it, fading from one to the other ([over] says which pass this
/// is).
void paintFrontLegs(MascotBrush brush, MascotPose pose, {required bool over}) {
  final shown = 1 - pose[MascotPart.rolled].clamp(0.0, 1.0);
  for (final (x, y, side) in _frontPaws(pose)) {
    final beside = (((x - pose[MascotPart.headX]).abs() - 28) / 12).clamp(
      0.0,
      1.0,
    );
    final front = ((-y - 24) / 14).clamp(0.0, 1.0) * (1 - beside);
    if (over) {
      brush.faded(front * shown, () => _frontLeg(brush, pose, x, y, side));
    } else if (front < 1) {
      brush.faded(shown, () => _frontLeg(brush, pose, x, y, side));
    }
  }
}

List<(double, double, double)> _frontPaws(MascotPose pose) => [
  (pose[MascotPart.pawLeftX], pose[MascotPart.pawLeftY], -1),
  (pose[MascotPart.pawRightX], pose[MascotPart.pawRightY], 1),
];

void _frontLeg(
  MascotBrush brush,
  MascotPose pose,
  double x,
  double y,
  double side,
) {
  final width = 15.75 * pose[MascotPart.arms];
  if (width > 0.8) {
    final from = Offset(
      side * 12 * _build +
          pose[MascotPart.headX] * 0.3 +
          28 * pose[MascotPart.rolled],
      pose[MascotPart.body0Y] * 0.55,
    );
    // The elbow swings out as the paw goes up.
    final elbow = side * (5 + 12 * ((-y - 8) / 24).clamp(0.0, 1.0));
    final leg = Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(
        (from.dx + x) / 2 + elbow,
        mix(from.dy, y, 0.6),
        x,
        y - 6,
      );
    brush.canvas
      ..drawPath(
        leg,
        brush.stroke(
          MascotPalette.outline.withValues(alpha: 0.75),
          width + (brush.simple ? 3 : 1.8),
        ),
      )
      ..drawPath(leg, brush.stroke(MascotPalette.fur, width));
  }
  paintPaw(
    brush,
    Offset(x, y + 2),
    pose[MascotPart.paws],
    palm: pose[MascotPart.palms] * ((-y - 40) / 20).clamp(0.0, 1.0),
  );
}

void paintPaw(
  MascotBrush brush,
  Offset ground,
  double size, {
  double wide = 1,
  double palm = 0,
}) {
  if (size < 0.03) return;
  final center = ground - Offset(0, 5 * size);
  final rect = Rect.fromCenter(
    center: center,
    width: 21 * size * wide,
    height: mix(14, 19, palm) * size,
  );
  brush.canvas
    ..drawOval(rect, Paint()..color = MascotPalette.fur)
    ..drawOval(rect, brush.line(1.1, 0.8));
  if (palm > 0) {
    final pad = MascotPalette.innerEar.withValues(alpha: palm.clamp(0.0, 1.0));
    brush.oval(center + Offset(0, 3 * size), 4.6 * size, 3.4 * size, pad);
    for (final (dx, dy) in const [(-5.6, -1.8), (0.0, -4.8), (5.6, -1.8)]) {
      brush.oval(center + Offset(dx, dy) * size, 2 * size, 2.3 * size, pad);
    }
  }
  if (brush.simple || palm >= 1) return;
  final toes = Path();
  for (final k in const [-3.4, 3.4]) {
    toes
      ..moveTo(ground.dx + k * size, ground.dy - 4.6 * size)
      ..lineTo(ground.dx + k * size * 1.05, ground.dy - 0.4 * size);
  }
  brush.canvas.drawPath(toes, brush.line(1, 0.8 * (1 - palm)));
}

/// The white ruff under his chin; it goes away when he lies down.
void paintRuff(MascotBrush brush, MascotPose pose) {
  final top = pose[MascotPart.body0Y];
  final size =
      ((-top - 40) / 30).clamp(0.0, 1.0) *
      ((-pose[MascotPart.headY] - 35) / 10).clamp(0.0, 1.0);
  if (size < 0.05) return;
  final center = Offset(
    pose[MascotPart.headX] * 0.7 + brush.lag.dx * 0.4,
    mix(pose[MascotPart.headY] + 36.7, top * 0.6, 0.35),
  );
  final path = furPath(
    blob(center, 23 * _build, 17 * size, seed: 13, wobble: 0.06),
    tufts: brush.simple ? 11 : 19,
    length: (f) => (f > 0.2 && f < 0.8 ? 9 : 2) * brush.tuft * size,
    flow: const Offset(0, 0.75),
    lag: brush.lag,
    seed: 13,
  );
  brush.fill(path, MascotPalette.ruff);
  brush.canvas.drawPath(path, brush.line(0.9, 0.42));
}
