import 'dart:math' as math;
import 'dart:ui';

import '../mascot_pose.dart';
import 'fur.dart';
import 'mascot_brush.dart';
import 'mascot_palette.dart';

const _headSize = 1.08;
const _faceDrop = 6.0;

/// Head, ears and face. The face slides across the head when he turns or
/// looks up, which reads as a turn without any 3D.
void paintHead(MascotBrush brush, MascotPose pose) {
  final canvas = brush.canvas
    ..save()
    ..translate(pose[MascotPart.headX], pose[MascotPart.headY]);
  // The shadow of the head on the chest.
  brush.oval(
    const Offset(2, 25 * _headSize),
    30 * _headSize,
    9,
    const Color(0x29785C3E),
  );
  canvas
    ..rotate(pose[MascotPart.tilt])
    ..scale(_headSize);
  _Face(brush, pose)
    ..ear(-1)
    ..ear(1)
    ..skull()
    ..muzzle()
    ..blush()
    ..eye(-1)
    ..eye(1)
    ..noseAndMouth()
    ..whiskers();
  canvas.restore();
}

class _Face {
  _Face(this.brush, this.pose)
    : turn = pose[MascotPart.turn],
      up = pose[MascotPart.pitch] * 6;

  final MascotBrush brush;
  final MascotPose pose;
  final double turn;
  final double up;

  Canvas get canvas => brush.canvas;
  bool get simple => brush.simple;

  /// Where a feature at [x] lands once the head turns.
  double slide(double x) => x * (1 - 0.1 * turn.abs()) + turn * 9;

  void ear(double s) {
    final flat = pose[MascotPart.earsFlat];
    final swing = pose[s < 0 ? MascotPart.earLeft : MascotPart.earRight];
    final color = s < 0 ? MascotPalette.black : MascotPalette.orange;
    canvas
      ..save()
      ..translate(s * 23 - turn * 3, -21 - up / 3 + flat * 5)
      ..rotate(s * (flat * 0.95 - swing * 0.55 + 0.05))
      ..scale(0.8 * (1 - 0.1 * turn * s) * s, 0.8 * (1 - flat * 0.12));
    final outer = Path()
      ..moveTo(-15, 6)
      ..quadraticBezierTo(-8, -20, 9, -33)
      ..quadraticBezierTo(20, -14, 16, 12)
      ..close();
    final inner = Path()
      ..moveTo(-6, 4)
      ..quadraticBezierTo(-2, -14, 8, -23)
      ..quadraticBezierTo(13.5, -10, 10.5, 6)
      ..close();
    final hairs = Path()
      ..moveTo(-5, 5)
      ..quadraticBezierTo(-6, -2, 1, -9)
      ..moveTo(-1, 6)
      ..quadraticBezierTo(-2, -2, 5, -10)
      ..moveTo(4, 6)
      ..quadraticBezierTo(3, 0, 8, -6);
    brush.fill(outer, color);
    canvas.drawPath(outer, brush.stroke(color, 3.5));
    brush.fill(inner, MascotPalette.innerEar);
    canvas
      ..drawPath(hairs, brush.stroke(MascotPalette.fur, simple ? 2.6 : 1.7))
      ..restore();
  }

  void skull() {
    const half = [
      Offset(0, -33),
      Offset(20, -30),
      Offset(35, -16),
      Offset(44.3, 3),
      Offset(40, 19),
      Offset(21, 29),
      Offset(0, 32),
    ];
    final path = furPath(
      smoothCurve([
        ...half,
        for (var i = 5; i > 0; i--) Offset(-half[i].dx, half[i].dy),
      ]),
      tufts: simple ? 26 : 46,
      length: _cheeks,
      flow: const Offset(0, 0.4),
      lag: brush.lag,
      seed: 7,
    );
    brush.fill(path, MascotPalette.fur);
    canvas
      ..save()
      ..clipPath(path);
    brush.shade(
      const Rect.fromLTRB(-60, -60, 60, 60),
      const Offset(0, 6),
      42,
      0.26,
    );
    void patch(
      double x,
      double y,
      double rx,
      double ry,
      Color color,
      double s,
    ) => brush.patch(
      blob(Offset(slide(x), y + up * 0.5), rx, ry, seed: s, wobble: 0.09),
      color: color,
      tufts: 16,
      length: 3,
      hang: 0.7,
      still: true,
      seed: s,
    );
    // Reaches under the eye, so its closed lid lies on the patch.
    patch(-27, -15, 22, 28, MascotPalette.black, 3);
    patch(27, -19, 22, 23, MascotPalette.orange, 8);
    patch(36, 15, 10, 8, MascotPalette.orange, 21);
    const area = Size(22, 20);
    brush
      ..strands(Offset(slide(-27), -18), area, MascotPalette.blackStrand, 71)
      ..strands(Offset(slide(27), -18), area, MascotPalette.orangeStrand, 83);
    canvas
      ..restore()
      ..drawPath(path, brush.line(1, 0.62));
  }

  /// Long tufts on the cheeks, short on the crown.
  double _cheeks(double f) {
    final gap = math.min((f - 0.33).abs(), (f - 0.67).abs());
    final length = gap < 0.09
        ? 9.5
        : gap < 0.15
        ? 5.5
        : f < 0.17 || f > 0.83
        ? 1.6
        : 3.2;
    return length * brush.tuft;
  }

  void muzzle() {
    for (final s in const [-1.0, 1.0]) {
      brush.oval(
        Offset(slide(s * 6.5), 14 + up + _faceDrop / 2),
        8.1,
        6.3,
        const Color(0xEBFFFFFF),
      );
    }
  }

  void blush() {
    final alpha = 0.42 * pose[MascotPart.blush].clamp(0.0, 1.0);
    if (alpha < 0.01) return;
    for (final s in const [-1.0, 1.0]) {
      brush.oval(
        Offset(slide(s * 26), 11 + up + _faceDrop * 0.6),
        7.5,
        4.4,
        MascotPalette.blush.withValues(alpha: alpha),
      );
    }
  }

  /// Two lids that meet on one curve, so a closed eye is the same shape as
  /// an open one and nothing is swapped halfway.
  void eye(double s) {
    final e = simple ? 1.02 : 0.88;
    final open = pose[MascotPart.eyeOpen].clamp(0.0, 1.15);
    final bend = pose[MascotPart.eyeBend];
    final w = 9.4 * e;
    final h = 12.6 * e;
    final rest = (bend > 0 ? -11 : -8.5) * bend * e * (1 - open);
    final top = rest - h * open * 1.25;
    final bottom =
        rest +
        h *
            open *
            1.12 *
            mix(0.35, 1, pose[MascotPart.lowerLid].clamp(0.0, 1.0));
    final upper = Path()
      ..moveTo(-w, 0)
      ..cubicTo(-w * 0.72, top, w * 0.72, top, w, 0);
    final lower = Path()
      ..moveTo(w, 0)
      ..cubicTo(w * 0.72, bottom, -w * 0.72, bottom, -w, 0);

    canvas
      ..save()
      ..translate(slide(s * 19), _faceDrop - 1 + up)
      ..rotate(s * (pose[MascotPart.eyeSad] - 0.05))
      ..scale(1 - 0.12 * math.max(0, -turn * s), 1);
    if (open > 0.02) {
      canvas
        ..save()
        ..clipPath(
          Path.from(upper)
            ..cubicTo(w * 0.72, bottom, -w * 0.72, bottom, -w, 0)
            ..close(),
        );
      _iris(e, w, h, bottom);
      // The shadow of the upper lid.
      canvas
        ..drawRect(
          Rect.fromLTWH(-w - 2, top - 2, w * 2 + 4, h * 0.42),
          Paint()..color = const Color(0x33141612),
        )
        ..restore();
    }
    final width = (simple ? 3.2 : 2.5) * e;
    // On the black patch a closed lid turns light, or it would vanish. The
    // dark edge keeps it visible where it leaves the patch.
    final light = s < 0 ? (1.3 - open * 2.6).clamp(0.0, 1.0) : 0.0;
    canvas.drawPath(
      upper,
      brush.stroke(MascotPalette.feature, width * (1 + 0.8 * light)),
    );
    if (light > 0) {
      canvas.drawPath(
        upper,
        brush.stroke(MascotPalette.lidOnBlack.withValues(alpha: light), width),
      );
    }
    final lowerAlpha = (open / 0.2).clamp(0.0, 1.0);
    if (lowerAlpha > 0) {
      canvas.drawPath(
        lower,
        brush.stroke(
          MascotPalette.feature.withValues(alpha: lowerAlpha),
          (simple ? 1.8 : 1.3) * e,
        ),
      );
    }
    canvas.restore();
  }

  void _iris(double e, double w, double h, double bottom) {
    final wide = pose[MascotPart.pupil].clamp(0.0, 1.0);
    final wet = pose[MascotPart.wet].clamp(0.0, 1.0);
    final look = Offset(
      pose[MascotPart.lookX].clamp(-1.2, 1.2) * 3.6 * e,
      pose[MascotPart.lookY].clamp(-1.2, 1.2) * 3 * e,
    );
    canvas.drawRect(
      Rect.fromLTRB(-w - 2, -h * 1.4, w + 2, h * 1.4),
      Paint()
        ..shader = Gradient.radial(
          const Offset(0, 2),
          w * 1.25,
          const [
            MascotPalette.irisLight,
            MascotPalette.iris,
            MascotPalette.irisEdge,
          ],
          const [0, 0.6, 1],
        ),
    );
    brush
      ..oval(
        look,
        mix(1.9, 7, wide) * e,
        mix(7.6, 8.4, wide) * e,
        const Color(0xFF0D0E10),
      )
      ..oval(
        Offset(look.dx * 0.7 + 2.8 * e, look.dy * 0.6 - 3.5 * e),
        2.5 * e,
        2.9 * e,
        const Color(0xF5FFFFFF),
      )
      ..oval(
        Offset(look.dx * 0.7 - 2.8 * e, look.dy * 0.6 + 3.2 * e),
        (1.1 + 0.9 * wet) * e,
        (1.1 + 0.9 * wet) * e,
        const Color(0xBFFFFFFF),
      );
    if (wet > 0) {
      brush.oval(
        Offset(0, bottom * 0.74),
        w * 0.72,
        2.2,
        const Color(0xFFE2F0FA).withValues(alpha: 0.55 * wet),
      );
    }
  }

  void noseAndMouth() {
    final x = slide(0) + turn * 2;
    final y = 9 + up * 1.15 + _faceDrop / 2;
    brush.fill(
      Path()
        ..moveTo(x - 4.6, y - 1.6)
        ..quadraticBezierTo(x, y - 3.6, x + 4.6, y - 1.6)
        ..quadraticBezierTo(x + 2.4, y + 3, x, y + 3.2)
        ..quadraticBezierTo(x - 2.4, y + 3, x - 4.6, y - 1.6),
      MascotPalette.nose,
    );

    final lip = y + 6;
    final open = pose[MascotPart.mouthOpen].clamp(0.0, 1.3);
    if (open > 0.02) {
      final fade = (open / 0.12).clamp(0.0, 1.0);
      final half = 5.5 + 1.5 * open;
      brush
        ..fill(
          Path()
            ..moveTo(x - half, lip + 0.6)
            ..quadraticBezierTo(x, lip + 2, x + half, lip + 0.6)
            ..cubicTo(
              x + 5 + open,
              lip + 15 * open,
              x - 5 - open,
              lip + 15 * open,
              x - half,
              lip + 0.6,
            ),
          MascotPalette.mouth.withValues(alpha: fade),
        )
        ..oval(
          Offset(x, lip + 8.6 * open),
          4,
          2.8 * open,
          MascotPalette.tongue.withValues(alpha: fade),
        );
    }
    final curve = pose[MascotPart.mouth];
    final line = Path()
      ..moveTo(x, y + 3)
      ..lineTo(x, lip);
    for (final s in const [-1.0, 1.0]) {
      line
        ..moveTo(x, lip)
        ..cubicTo(
          x + s * 1.5,
          lip + 1 + 3.4 * curve,
          x + s * 6,
          lip + 1 + 3.6 * curve,
          x + s * 8,
          lip + 0.4 - 2.6 * curve,
        );
    }
    canvas.drawPath(
      line,
      brush.stroke(MascotPalette.feature, simple ? 2.4 : 1.6),
    );
  }

  void whiskers() {
    final droop = pose[MascotPart.whiskers];
    final path = Path();
    for (final s in const [-1.0, 1.0]) {
      for (final (k, dy) in const [(0, -5.0), (1, 1.0), (2, 7.0)]) {
        final x = slide(s * 15);
        final y = 12 + k * 2.6 + up;
        path
          ..moveTo(x, y)
          ..quadraticBezierTo(
            x + s * 15,
            y - 3 + dy * 0.3 + droop * 3,
            x + s * 31 + brush.lag.dx * 0.5,
            y + dy + droop * 9 + brush.lag.dy * 0.5,
          );
      }
    }
    canvas.drawPath(
      path,
      brush.stroke(MascotPalette.whiskers, simple ? 1.5 : 0.95),
    );
  }
}
