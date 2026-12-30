import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../app/theme/app_motion.dart';
import '../../../../../core/extensions/context_extensions.dart';
import '../../../../../core/services/haptics_service.dart';
import '../../../domain/mascot/mascot_mood.dart';
import 'mascot_behavior.dart';
import 'mascot_controller.dart';
import 'mascot_painter.dart';

/// Kairo, the calico cat. Shows [mood] and reacts to what happens
/// (docs/engineering/design-system.md § Kairo, the cat):
///
/// - Idle life: breathing, blinks, a swaying tail, and every few seconds a
///   cat thing ([MascotBehavior]). All of it stops under reduced motion.
/// - His eyes follow a finger on him. Tap: ear twitch + a small cat thing +
///   selection haptic; one tap in five says "miau"; three taps in a row make
///   him purr; tapping while asleep lets a "z" drift up.
/// - Petting (a sideways drag): he leans in and purrs with a soft haptic.
///   Only where he answers taps, so he never takes a swipe from a page.
/// - Long press: [onLongPress] (the app opens Focus).
/// - [hopTrigger] increases (a task was completed): a hop, or a somersault
///   with [bigHops] or when it was the last task of the day.
/// - [progress] lights the tail from its base.
/// - Back in the app after hours away, he greets you with a slow blink.
/// - He lies down and gets up between moods; under reduced motion he snaps.
class KairoMascot extends StatefulWidget {
  const KairoMascot({
    required this.mood,
    this.hopTrigger = 0,
    this.bigHops = false,
    this.progress = 0,
    this.onTap,
    this.onLongPress,
    this.cue,
    this.cueTrigger = 0,
    this.size = 120,
    this.random,
    super.key,
  });

  final MascotMood mood;

  /// Any increase makes the cat hop once; pass e.g. today's completed count.
  final int hopTrigger;

  /// Every hop is a somersault (milestones, a finished goal).
  final bool bigHops;

  /// 0..1 of the day done.
  final double progress;

  /// Called after the cat reacts to a tap (Hoy rotates the suggestion).
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// A cat thing to perform each time [cueTrigger] increases.
  final MascotBehavior? cue;
  final int cueTrigger;
  final double size;

  /// Injectable for deterministic tests.
  final math.Random? random;

  @override
  State<KairoMascot> createState() => _KairoMascotState();
}

enum _Bubble { meow, sleepy }

class _KairoMascotState extends State<KairoMascot>
    with SingleTickerProviderStateMixin {
  late final math.Random _random = widget.random ?? math.Random();
  late final MascotController _controller = MascotController(
    vsync: this,
    mood: widget.mood,
    random: _random,
  );
  _Bubble? _bubble;
  int _bubbleId = 0;
  Timer? _bubbleTimer;
  Timer? _purrTimer;
  Timer? _tapsTimer;
  int _taps = 0;
  DateTime? _leftAt;
  late final AppLifecycleListener _lifecycle;

  static const _awayFor = Duration(hours: 3);
  static const _purrEvery = Duration(milliseconds: 130);

  bool get _interactive => widget.onTap != null || widget.onLongPress != null;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () => _leftAt = DateTime.now(),
      onShow: _welcomeBack,
    );
  }

  void _welcomeBack() {
    final leftAt = _leftAt;
    _leftAt = null;
    if (leftAt == null || widget.mood == MascotMood.sleeping) return;
    if (DateTime.now().difference(leftAt) < _awayFor) return;
    _controller.perform(MascotBehavior.slowBlink);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.reduced = context.motion.reduced;
  }

  @override
  void didUpdateWidget(KairoMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.setMood(widget.mood);
    if (widget.hopTrigger > oldWidget.hopTrigger) {
      final dayDone =
          widget.mood == MascotMood.happy && oldWidget.mood != MascotMood.happy;
      _controller.hop(big: widget.bigHops || dayDone);
    }
    final cue = widget.cue;
    if (cue != null && widget.cueTrigger > oldWidget.cueTrigger) {
      _controller.perform(cue);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _bubbleTimer?.cancel();
    _tapsTimer?.cancel();
    _purrTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onTap() {
    final haptics = registeredHaptics;
    if (haptics != null) unawaited(haptics.selection());
    _tapsTimer?.cancel();
    _tapsTimer = Timer(const Duration(milliseconds: 700), () => _taps = 0);
    if (++_taps >= 3) {
      _controller.purr();
    } else {
      _controller.poke();
    }
    widget.onTap?.call();

    final bubble = widget.mood == MascotMood.sleeping
        ? _Bubble.sleepy
        : (_random.nextInt(5) == 0 ? _Bubble.meow : null);
    if (bubble == null) return;
    _bubbleTimer?.cancel();
    setState(() {
      _bubble = bubble;
      _bubbleId++;
    });
    _bubbleTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _bubble = null);
    });
  }

  /// Turns his eyes to a finger at [local].
  void _follow(Offset local) {
    final size = widget.size;
    _controller.look(
      (local.dx / size - 0.45) * 2.4,
      (local.dy / size - 0.5) * 2.4,
    );
  }

  void _startPetting(DragStartDetails details) {
    _follow(details.localPosition);
    if (context.motion.reduced) return;
    _controller.pet(touching: true);
    _purrTimer?.cancel();
    _purrTimer = Timer.periodic(_purrEvery, (_) {
      final haptics = registeredHaptics;
      if (haptics != null) unawaited(haptics.purr());
    });
  }

  void _stopPetting() {
    _purrTimer?.cancel();
    _controller
      ..pet(touching: false)
      ..look(0, 0);
  }

  String _label(BuildContext context) {
    final l10n = context.l10n;
    return switch (widget.mood) {
      MascotMood.idle => l10n.mascotIdle,
      MascotMood.focused => l10n.mascotFocused,
      MascotMood.happy => l10n.mascotHappy,
      MascotMood.worried => l10n.mascotWorried,
      MascotMood.sad => l10n.mascotSad,
      MascotMood.sleeping => l10n.mascotSleeping,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: _label(context),
      image: true,
      onTap: _onTap,
      onLongPress: widget.onLongPress,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _onTap,
        onTapDown: (details) => _follow(details.localPosition),
        onTapUp: (_) => _controller.look(0, 0),
        onTapCancel: () => _controller.look(0, 0),
        onLongPress: widget.onLongPress,
        onHorizontalDragStart: _interactive ? _startPetting : null,
        onHorizontalDragUpdate: _interactive
            ? (details) => _follow(details.localPosition)
            : null,
        onHorizontalDragEnd: _interactive ? (_) => _stopPetting() : null,
        onHorizontalDragCancel: _interactive ? _stopPetting : null,
        child: SizedBox.square(
          dimension: widget.size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                // He repaints every frame; what is around him does not.
                child: RepaintBoundary(
                  child: ListenableBuilder(
                    listenable: _controller,
                    builder: (context, _) => CustomPaint(
                      painter: MascotPainter(
                        pose: _controller.pose,
                        lag: _controller.lag,
                        progress: widget.progress,
                      ),
                    ),
                  ),
                ),
              ),
              if (_bubble != null)
                _BubbleView(
                  key: ValueKey(_bubbleId),
                  text: _bubble == _Bubble.meow ? context.l10n.mascotMeow : 'z',
                  size: widget.size,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "miau" or "z" rising from the cat's head and fading out.
class _BubbleView extends StatelessWidget {
  const _BubbleView({required this.text, required this.size, super.key});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final motion = context.motion;
    final drift = motion.reduced ? 0.0 : size * 0.18;

    return Positioned(
      right: size * 0.02,
      top: -size * 0.02,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: motion.reduced
            ? KairoMotion.reducedDuration
            : const Duration(milliseconds: 1400),
        builder: (context, t, child) => Opacity(
          // Fade in fast, hold, fade out over the last third.
          opacity: t < 0.15 ? t / 0.15 : (t > 0.66 ? (1 - t) / 0.34 : 1),
          child: Transform.translate(
            offset: Offset(0, -drift * t),
            child: child,
          ),
        ),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: colors.surfaceRaised,
            shape: const StadiumBorder(),
            shadows: const [
              BoxShadow(
                color: Color(0x1F000000),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            child: Text(
              text,
              style: context.typography.footnote.copyWith(
                color: colors.label,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
