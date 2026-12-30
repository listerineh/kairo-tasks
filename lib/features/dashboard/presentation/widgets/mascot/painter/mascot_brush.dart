import 'dart:math' as math;
import 'dart:ui';

import 'fur.dart';
import 'mascot_palette.dart';

/// What every piece of the cat needs to draw: the canvas, the level of
/// detail and how the fur trails behind the current move.
class MascotBrush {
  MascotBrush(this.canvas, {required this.simple, required this.lag});

  final Canvas canvas;

  /// Few tufts and thick features, for a small cat.
  final bool simple;
  final Offset lag;

  double get tuft => simple ? 1.125 : 1.25;

  void fill(Path path, Color color) =>
      canvas.drawPath(path, Paint()..color = color);

  void oval(Offset center, double rx, double ry, Color color) =>
      canvas.drawOval(
        Rect.fromCenter(center: center, width: rx * 2, height: ry * 2),
        Paint()..color = color,
      );

  /// The soft line around fur and paws, bolder on a small cat.
  Paint line(double width, double alpha) => stroke(
    MascotPalette.outline.withValues(alpha: alpha),
    simple ? width * 1.7 : width,
  );

  Paint stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// A calico patch with a tufted edge.
  void patch(
    List<Offset> shape, {
    required Color color,
    required double seed,
    int tufts = 18,
    double length = 4.5,
    double hang = 0.8,
    bool still = false,
  }) => fill(
    furPath(
      shape,
      tufts: simple ? 10 : tufts,
      length: (_) => length,
      flow: Offset(0, hang),
      lag: still ? Offset.zero : lag,
      seed: seed,
    ),
    color,
  );

  /// Short hairs inside a patch.
  void strands(Offset center, Size area, Color color, double seed) {
    if (simple) return;
    final path = Path();
    for (var i = 0; i < 7; i++) {
      final dx = (noise(seed + i) - 0.5) * area.width;
      final x = center.dx + dx;
      final y = center.dy + (noise(seed + i * 7) - 0.5) * area.height;
      final l = 4 + 3 * noise(seed + i * 3);
      path
        ..moveTo(x, y)
        ..quadraticBezierTo(
          x + dx * 0.05,
          y + l * 0.6,
          x + dx * 0.14 + lag.dx * 0.3,
          y + l,
        );
    }
    canvas.drawPath(path, stroke(color, 0.9));
  }

  /// Darkens the fur toward the edges and the ground.
  void shade(Rect area, Offset center, double radius, double alpha) =>
      canvas.drawRect(
        area,
        Paint()
          ..shader = Gradient.radial(
            center - Offset(0, radius * 0.3),
            radius * 1.25,
            [
              MascotPalette.shade.withValues(alpha: 0),
              MascotPalette.shade.withValues(alpha: alpha),
            ],
            null,
            TileMode.clamp,
            null,
            center - Offset(0, radius * 0.55),
            radius * 0.35,
          ),
      );

  /// Draws [content] at [opacity], as one piece.
  void faded(double opacity, void Function() content) {
    if (opacity <= 0.01) return;
    if (opacity >= 0.99) return content();
    canvas.saveLayer(
      null,
      Paint()..color = Color.fromRGBO(0, 0, 0, math.min(1, opacity)),
    );
    content();
    canvas.restore();
  }
}
