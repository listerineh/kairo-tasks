import 'dart:math' as math;
import 'dart:ui';

double mix(double a, double b, double t) => a + (b - a) * t;

/// A fixed "random" 0..1 for [n]: tufts must not change between frames.
double noise(double n) {
  final s = math.sin(n * 127.1 + 11.7) * 43758.5453;
  return s - s.floorToDouble();
}

/// Samples a smooth curve (Catmull-Rom) through [points].
List<Offset> smoothCurve(
  List<Offset> points, {
  int steps = 6,
  bool closed = true,
}) {
  final n = points.length;
  Offset at(int i) => closed ? points[(i + n) % n] : points[i.clamp(0, n - 1)];
  final out = <Offset>[];
  for (var i = 0; i < (closed ? n : n - 1); i++) {
    final a = at(i - 1);
    final b = at(i);
    final c = at(i + 1);
    final d = at(i + 2);
    for (var s = 0; s < steps; s++) {
      final t = s / steps;
      final t2 = t * t;
      out.add(
        (b * 2 +
                (c - a) * t +
                (a * 2 - b * 5 + c * 4 - d) * t2 +
                (b * 3 - a - c * 3 + d) * (t2 * t)) *
            0.5,
      );
    }
  }
  if (!closed) out.add(points.last);
  return out;
}

/// A slightly irregular oval, for patches and the chest ruff.
List<Offset> blob(
  Offset center,
  double rx,
  double ry, {
  required double seed,
  double wobble = 0.16,
}) => smoothCurve([
  for (var i = 0; i < 9; i++)
    () {
      final a = i / 9 * 2 * math.pi - math.pi / 2;
      final r = 1 - wobble + 2 * wobble * noise(seed + i * 5);
      return center + Offset(math.cos(a) * rx * r, math.sin(a) * ry * r);
    }(),
], steps: 4);

/// The outline of [curve] made of [tufts] soft tufts.
///
/// [length] gives the tuft length at each fraction of the way round. Tips
/// hang along [flow] and trail behind a move by [lag].
Path furPath(
  List<Offset> curve, {
  required int tufts,
  required double Function(double f) length,
  required double seed,
  Offset flow = Offset.zero,
  Offset lag = Offset.zero,
}) {
  final n = curve.length;
  final distance = List<double>.filled(n + 1, 0);
  for (var i = 0; i < n; i++) {
    distance[i + 1] = distance[i] + (curve[(i + 1) % n] - curve[i]).distance;
  }
  final total = distance[n];
  var j = 0;
  // The point at fraction f and the outward normal there. Fractions only
  // grow, so the search continues where it stopped.
  (Offset, Offset) at(double f) {
    final target = f * total;
    while (j < n - 1 && distance[j + 1] < target) {
      j++;
    }
    final a = curve[j];
    final b = curve[(j + 1) % n];
    final step = distance[j + 1] - distance[j];
    final along = b - a;
    final l = along.distance == 0 ? 1.0 : along.distance;
    return (
      Offset.lerp(a, b, step == 0 ? 0 : (target - distance[j]) / step)!,
      Offset(along.dy / l, -along.dx / l),
    );
  }

  final first = at(0);
  var (from, fromNormal) = first;
  final path = Path()..moveTo(from.dx, from.dy);
  for (var i = 1; i <= tufts; i++) {
    final (to, toNormal) = i == tufts
        ? first
        : at(i / tufts - 0.18 / tufts + noise(seed + i) * 0.36 / tufts);
    final l = length((i - 0.5) / tufts) * (0.65 + 0.6 * noise(seed * 3 + i));
    final tip =
        Offset.lerp(from, to, 0.6)! +
        (fromNormal + toNormal) * (l / 2) +
        flow * l +
        lag * (l * 0.12);
    final out = from + fromNormal * (l * 0.8);
    final back = to + toNormal * (l * 0.4);
    // Three curves, so the tip is round and never a spike.
    final before = Offset.lerp(out, tip, 0.72)!;
    final after = Offset.lerp(tip, back, 0.3)!;
    path
      ..quadraticBezierTo(out.dx, out.dy, before.dx, before.dy)
      ..quadraticBezierTo(tip.dx, tip.dy, after.dx, after.dy)
      ..quadraticBezierTo(back.dx, back.dy, to.dx, to.dy);
    from = to;
    fromNormal = toNormal;
  }
  return path..close();
}
