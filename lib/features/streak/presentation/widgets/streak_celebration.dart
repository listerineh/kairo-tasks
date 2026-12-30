import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../app/theme/app_motion.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../dashboard/domain/mascot/mascot_mood.dart';
import '../../../dashboard/presentation/widgets/mascot/kairo_mascot.dart';
import '../../../tasks/domain/streak.dart';
import 'streak_confetti.dart';
import 'streak_counter.dart';

/// The day's streak earned (direction A, "Llama"): full screen on ink,
/// Kairo hops, the number rolls from yesterday's count, apricot confetti.
/// Milestones (7, 30, 100, 365) add a lime ring and a milestone line.
/// Closes on tap, swipe down, or by itself.
Future<void> showStreakCelebration(
  BuildContext context,
  int streak, {
  VoidCallback? onOpenStreak,
}) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    opaque: false,
    barrierDismissible: true,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 240),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, _, _) =>
        StreakCelebration(streak: streak, onOpenStreak: onOpenStreak),
    transitionsBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  ),
);

class StreakCelebration extends StatefulWidget {
  const StreakCelebration({
    required this.streak,
    this.onOpenStreak,
    this.autoClose = true,
    super.key,
  });

  final int streak;
  final VoidCallback? onOpenStreak;

  /// Off in goldens and some tests.
  final bool autoClose;

  /// How long it stays before closing by itself.
  static const stay = Duration(milliseconds: 3600);
  static const stayMilestone = Duration(milliseconds: 5200);

  @override
  State<StreakCelebration> createState() => _StreakCelebrationState();
}

class _StreakCelebrationState extends State<StreakCelebration>
    with TickerProviderStateMixin {
  late final AnimationController _roll = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final AnimationController _confetti = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _milestone ? 3200 : 2600),
  );
  Timer? _close;
  Timer? _hop;
  var _hops = 0;
  var _started = false;

  bool get _milestone => Streak.isMilestone(widget.streak);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.motion.reduced) {
      _roll.value = 1;
      _confetti.value = 1;
    } else {
      unawaited(_confetti.forward());
      // The number rolls once Kairo has landed his first hop.
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        if (mounted) unawaited(_roll.forward().then((_) => _haptic()));
      });
      _hop = Timer.periodic(const Duration(milliseconds: 1100), (_) {
        if (mounted) setState(() => _hops++);
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _hops++);
      });
    }
    if (context.motion.reduced) _haptic();
    if (widget.autoClose) {
      _close = Timer(
        _milestone ? StreakCelebration.stayMilestone : StreakCelebration.stay,
        _dismiss,
      );
    }
  }

  void _haptic() {
    final haptics = registeredHaptics;
    if (haptics == null) return;
    unawaited(haptics.celebrated());
    if (_milestone) {
      // A second beat for milestones; there is no heavy impact on purpose.
      Future<void>.delayed(
        const Duration(milliseconds: 140),
        haptics.celebrated,
      );
    }
  }

  void _dismiss() {
    _close?.cancel();
    if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _close?.cancel();
    _hop?.cancel();
    _roll.dispose();
    _confetti.dispose();
    super.dispose();
  }

  String _milestoneLabel(BuildContext context) {
    final l10n = context.l10n;
    return switch (widget.streak) {
      7 => l10n.streakMilestone7,
      30 => l10n.streakMilestone30,
      100 => l10n.streakMilestone100,
      _ => l10n.streakMilestone365,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final type = context.typography;
    final l10n = context.l10n;
    final reduced = context.motion.reduced;
    final mascotSize = _milestone ? 168.0 : 190.0;

    final number = type.largeTitle.copyWith(
      fontSize: 84,
      height: 1,
      fontWeight: FontWeight.w800,
      letterSpacing: -3,
      color: colors.onInk,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _dismiss,
      onVerticalDragEnd: (d) {
        if ((d.primaryVelocity ?? 0) > 200) _dismiss();
      },
      child: Material(
        color: colors.ink,
        child: Stack(
          children: [
            if (!reduced)
              Positioned.fill(
                child: StreakConfetti(
                  animation: _confetti,
                  count: _milestone ? 30 : 22,
                  colors: [
                    colors.apricot,
                    colors.apricot,
                    const Color(0xFFF6C9A6),
                    colors.lime,
                    colors.tint,
                  ],
                ),
              ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.spacing24),
                  child: Semantics(
                    liveRegion: true,
                    label: l10n.streakCelebrationTitle(widget.streak),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_milestone) ...[
                          _MilestonePill(label: _milestoneLabel(context)),
                          const SizedBox(height: AppSpacing.spacing16),
                        ],
                        ExcludeSemantics(
                          child: SizedBox.square(
                            dimension: 232,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                if (_milestone)
                                  AnimatedBuilder(
                                    animation: _roll,
                                    builder: (context, _) => CustomPaint(
                                      size: const Size.square(232),
                                      painter: _RingPainter(
                                        progress: _roll.value,
                                        track: colors.onInk.withValues(
                                          alpha: 0.12,
                                        ),
                                        color: colors.lime,
                                      ),
                                    ),
                                  ),
                                KairoMascot(
                                  mood: MascotMood.happy,
                                  progress: 1,
                                  hopTrigger: _hops,
                                  bigHops: _milestone,
                                  size: mascotSize,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.spacing8),
                        ExcludeSemantics(
                          // Already huge: grows a little with the text size.
                          child: MediaQuery.withClampedTextScaling(
                            maxScaleFactor: 1.3,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  CupertinoIcons.flame_fill,
                                  size: 44,
                                  color: colors.apricot,
                                ),
                                const SizedBox(width: AppSpacing.spacing8),
                                StreakCounter(
                                  from: math.max(0, widget.streak - 1),
                                  to: widget.streak,
                                  animation: CurvedAnimation(
                                    parent: _roll,
                                    curve: KairoSpring.bouncy.curve,
                                  ),
                                  style: number,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.spacing12),
                        ExcludeSemantics(
                          child: Text(
                            _milestone
                                ? l10n.streakMilestoneBody(widget.streak)
                                : l10n.streakCelebrationTitle(widget.streak),
                            textAlign: TextAlign.center,
                            style: type.title3.copyWith(color: colors.onInk),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.spacing8),
                        Text(
                          _milestone
                              ? _next(context)
                              : l10n.streakCelebrationBody,
                          textAlign: TextAlign.center,
                          style: type.bodyMultiline.copyWith(
                            color: colors.onInkSecondary,
                          ),
                        ),
                        if (widget.onOpenStreak != null) ...[
                          const SizedBox(height: AppSpacing.spacing24),
                          _OpenButton(
                            label: l10n.streakSeeMine,
                            onPressed: () {
                              _dismiss();
                              widget.onOpenStreak!();
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _next(BuildContext context) {
    final next = Streak.nextMilestone(widget.streak);
    return next == null
        ? context.l10n.streakCelebrationBody
        : context.l10n.streakNextMilestone(next);
  }
}

class _MilestonePill extends StatelessWidget {
  const _MilestonePill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.lime,
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spacing16,
          vertical: AppSpacing.spacing8,
        ),
        child: Text(
          context.l10n.streakMilestoneBadge(label),
          style: context.typography.headline.copyWith(color: colors.onLime),
        ),
      ),
    );
  }
}

/// White pill on ink: the one action on the celebration.
class _OpenButton extends StatelessWidget {
  const _OpenButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      button: true,
      child: Pressable(
        onPressed: onPressed,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.spacing24,
            vertical: AppSpacing.spacing12,
          ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.onInk,
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          ),
          child: Text(
            label,
            style: context.typography.headline.copyWith(color: colors.ink),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.track,
    required this.color,
  });

  final double progress;
  final Color track;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final inner = rect.deflate(24);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawArc(inner, 0, math.pi * 2, false, stroke..color = track)
      ..drawArc(
        inner,
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        stroke..color = color,
      );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color || old.track != track;
}
