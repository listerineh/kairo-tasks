import 'package:flutter/material.dart';

import '../../app/theme/app_motion.dart';
import '../extensions/context_extensions.dart';
import 'kairo_loader_painter.dart';

/// The one loader of the app, "Ovillo": Kairo bats a ball of yarn that
/// rolls away and back while his head follows it.
///
/// - [KairoLoader.new]: the whole scene, for a screen or section loading.
/// - [KairoLoader.inline]: the ball alone, for buttons, pills and rows,
///   where a whole cat would be too small to read.
///
/// Under reduced motion it shows a still frame. The animation pauses
/// whenever its [TickerMode] is off (another route on top, a hidden tab).
class KairoLoader extends StatefulWidget {
  /// The whole Ovillo scene, [size] tall.
  const KairoLoader({super.key, this.size = 120})
    : color = null,
      _inline = false;

  /// The ball of yarn alone, [size] square, in [color] (clay by default;
  /// lime on `ink`).
  const KairoLoader.inline({super.key, this.size = 20, this.color})
    : _inline = true;

  final double size;
  final Color? color;
  final bool _inline;

  /// One loop of the scene and of the bouncing ball.
  static const sceneLoop = Duration(milliseconds: 1800);
  static const inlineLoop = Duration(milliseconds: 900);

  @override
  State<KairoLoader> createState() => _KairoLoaderState();
}

class _KairoLoaderState extends State<KairoLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget._inline ? KairoLoader.inlineLoop : KairoLoader.sceneLoop,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.motion.reduced) {
      _controller
        ..stop()
        ..value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final Widget art;
    if (widget._inline) {
      final color = widget.color ?? yarnColor;
      art = SizedBox.square(
        dimension: size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            painter: YarnBouncePainter(t: _controller.value, color: color),
          ),
        ),
      );
    } else {
      art = SizedBox(
        width: size * OvilloScenePainter.width / 160,
        height: size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            painter: OvilloScenePainter(
              frame: ovilloFrameAt(_controller.value),
            ),
          ),
        ),
      );
    }
    return Semantics(
      label: context.l10n.loading,
      liveRegion: true,
      child: ExcludeSemantics(child: RepaintBoundary(child: art)),
    );
  }
}
