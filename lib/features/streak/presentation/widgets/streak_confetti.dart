import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Falling apricot confetti (with a little pine and lime), drawn from one
/// animation value in 0..1. Decoration only: callers leave it out under
/// reduced motion.
class StreakConfetti extends StatelessWidget {
  const StreakConfetti({
    required this.animation,
    required this.colors,
    this.count = 22,
    super.key,
  });

  final Animation<double> animation;
  final List<Color> colors;
  final int count;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      size: Size.infinite,
      painter: ConfettiPainter(animation, colors: colors, count: count),
    ),
  );
}

class ConfettiPainter extends CustomPainter {
  ConfettiPainter(this.animation, {required this.colors, required this.count})
    : super(repaint: animation);

  final Animation<double> animation;
  final List<Color> colors;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      // Each piece starts a little later and falls at its own pace.
      final start = (i * 0.037) % 0.45;
      final local = ((t - start) / (1 - start)).clamp(0.0, 1.0);
      if (local <= 0 || local >= 1) continue;
      final x =
          (i * 47.0 + 13) % size.width + math.sin(local * math.pi * 3 + i) * 14;
      final y = -20 + local * (size.height + 40);
      final opacity = local > 0.85 ? (1 - local) / 0.15 : 1.0;
      paint.color = colors[i % colors.length].withValues(alpha: opacity);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(local * math.pi * 3 + i);
      final w = 8.0 + (i % 3) * 2;
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: w, height: w * 1.5),
            const Radius.circular(3),
          ),
          paint,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(ConfettiPainter old) =>
      old.count != count || old.colors != colors;
}
