import 'package:flutter/material.dart';

/// The streak number rolling from [from] to [to] like an odometer, driven by
/// [animation] (0 shows [from], 1 shows [to]). Read as [to] by screen
/// readers; the roll is decoration.
class StreakCounter extends StatelessWidget {
  const StreakCounter({
    required this.from,
    required this.to,
    required this.animation,
    required this.style,
    super.key,
  });

  final int from;
  final int to;
  final Animation<double> animation;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    // The real line height of the glyphs, so the roll never clips them.
    final painter = TextPainter(
      text: TextSpan(text: '$to', style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final line = painter.height;
    painter.dispose();
    Text number(int n) => Text('$n', style: style);
    return Semantics(
      label: '$to',
      excludeSemantics: true,
      child: SizedBox(
        height: line,
        child: ClipRect(
          child: AnimatedBuilder(
            animation: animation,
            builder: (context, _) => Stack(
              clipBehavior: Clip.none,
              children: [
                Transform.translate(
                  offset: Offset(0, -line * animation.value),
                  child: number(from),
                ),
                Transform.translate(
                  offset: Offset(0, line * (1 - animation.value)),
                  child: number(to),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
