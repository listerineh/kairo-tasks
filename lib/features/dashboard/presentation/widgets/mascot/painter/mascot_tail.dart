import 'dart:math' as math;
import 'dart:ui';

import '../mascot_pose.dart';
import 'fur.dart';
import 'mascot_brush.dart';
import 'mascot_palette.dart';

/// The thick orange tail with a black tip. [progress] (0..1 of the day)
/// lights a line from its base.
void paintTail(MascotBrush brush, MascotPose pose, double progress) {
  final spine = smoothCurve(
    [
      for (var i = 0; i < MascotPart.tailPoints; i++)
        Offset(
          pose.values[MascotPart.tail(i)],
          pose.values[MascotPart.tail(i) + 1],
        ),
    ],
    steps: 7,
    closed: false,
  );
  final n = spine.length;
  final left = <Offset>[];
  final right = <Offset>[];
  for (var i = 0; i < n; i++) {
    final along = spine[math.min(n - 1, i + 1)] - spine[math.max(0, i - 1)];
    final l = along.distance == 0 ? 1.0 : along.distance;
    final normal = Offset(along.dy / l, -along.dx / l) * _width(i / (n - 1));
    left.add(spine[i] + normal);
    right.add(spine[i] - normal);
  }

  final end = spine.last - spine[n - 3];
  final path = furPath(
    [...left, ...right.reversed],
    tufts: brush.simple ? 22 : 34,
    length: (_) => 4.6 * brush.tuft,
    flow: end / (end.distance == 0 ? 1 : end.distance) * 0.5,
    lag: brush.lag,
    seed: 41,
  );
  final canvas = brush.canvas;
  brush.fill(path, MascotPalette.orange);

  final from = ((n - 1) * 0.7).floor() + 1;
  final middle = spine[(from + n) ~/ 2];
  final tip = spine.last - spine[from];
  canvas
    ..save()
    ..clipPath(path);
  brush.patch(
    [
      for (final p in [
        ...left.skip(from),
        ...right.skip(from).toList().reversed,
      ])
        middle + (p - middle) * 1.7,
    ],
    color: MascotPalette.black,
    tufts: 16,
    length: 4,
    hang: 0,
    still: true,
    seed: 9,
  );
  // Hairs of the tip that reach back over the orange.
  final back = tip / (tip.distance == 0 ? 1 : tip.distance);
  final side = Offset(-back.dy, back.dx);
  for (final k in const [-0.7, 0.0, 0.7]) {
    final root = spine[from] + side * (_width(0.7) * k);
    canvas.drawPath(
      Path()
        ..moveTo(root.dx, root.dy)
        ..lineTo(root.dx - back.dx * 5, root.dy - back.dy * 5),
      brush.stroke(MascotPalette.black, 3),
    );
  }
  canvas.restore();

  final lit = progress.clamp(0.0, 1.0) * (n - 1);
  if (lit > 2) {
    final line = Path()..moveTo(spine[2].dx, spine[2].dy);
    for (var i = 3; i <= lit; i++) {
      line.lineTo(spine[i].dx, spine[i].dy);
    }
    canvas.drawPath(
      line,
      brush.stroke(MascotPalette.progress, brush.simple ? 3.6 : 2.6),
    );
  }
  canvas.drawPath(path, brush.line(0.9, 0.55));
}

/// Half the thickness at [f] of the way to the tip.
double _width(double f) {
  final belly =
      7.2 + 6.5 * math.sin((f * 1.05 + 0.18).clamp(0.0, 1.0) * math.pi * 0.72);
  if (f <= 0.86) return belly;
  final round = (f - 0.86) / 0.14;
  return belly * math.sqrt(1 - round * round * 0.85);
}
