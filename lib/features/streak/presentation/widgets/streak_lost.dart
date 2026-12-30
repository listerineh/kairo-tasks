import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../app/theme/app_motion.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../dashboard/domain/mascot/mascot_mood.dart';
import '../../../dashboard/presentation/widgets/mascot/kairo_mascot.dart';
import 'streak_counter.dart';

/// The streak went out (direction A): full screen on ink, a grey flame
/// letting off smoke, the number rolling down to 0 and Kairo sad. Shown once
/// per lost run, never blaming: the days stay in the calendar.
Future<void> showStreakLost(
  BuildContext context,
  int lost, {
  VoidCallback? onStart,
  VoidCallback? onOpenStreak,
}) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    opaque: false,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 240),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, _, _) =>
        StreakLost(lost: lost, onStart: onStart, onOpenStreak: onOpenStreak),
    transitionsBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  ),
);

class StreakLost extends StatefulWidget {
  const StreakLost({
    required this.lost,
    this.onStart,
    this.onOpenStreak,
    super.key,
  });

  /// Length of the run that went out.
  final int lost;

  /// "Empezar una nueva": opens a new task.
  final VoidCallback? onStart;
  final VoidCallback? onOpenStreak;

  @override
  State<StreakLost> createState() => _StreakLostState();
}

class _StreakLostState extends State<StreakLost> with TickerProviderStateMixin {
  late final AnimationController _roll = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final AnimationController _smoke = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.motion.reduced) {
      _roll.value = 1;
      _smoke.value = 0.4;
      return;
    }
    unawaited(_smoke.repeat());
    Future<void>.delayed(const Duration(milliseconds: 450), () {
      if (mounted) unawaited(_roll.forward());
    });
  }

  @override
  void dispose() {
    _roll.dispose();
    _smoke.dispose();
    super.dispose();
  }

  void _close() {
    if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  void _then(VoidCallback? action) {
    _close();
    action?.call();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final type = context.typography;
    final l10n = context.l10n;

    final number = type.largeTitle.copyWith(
      fontSize: 84,
      height: 1,
      fontWeight: FontWeight.w800,
      letterSpacing: -3,
      color: colors.onInk,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return GestureDetector(
      onVerticalDragEnd: (d) {
        if ((d.primaryVelocity ?? 0) > 200) _close();
      },
      child: Material(
        color: colors.ink,
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.spacing8),
                  child: IconButton(
                    tooltip: l10n.close,
                    onPressed: _close,
                    icon: Icon(CupertinoIcons.xmark, color: colors.onInk),
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.spacing24,
                    ),
                    child: Semantics(
                      liveRegion: true,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ExcludeSemantics(
                            child: _SmokingFlame(
                              smoke: _smoke,
                              color: colors.onInkSecondary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.spacing12),
                          ExcludeSemantics(
                            child: MediaQuery.withClampedTextScaling(
                              maxScaleFactor: 1.3,
                              child: StreakCounter(
                                from: widget.lost,
                                to: 0,
                                animation: CurvedAnimation(
                                  parent: _roll,
                                  curve: KairoSpring.smooth.curve,
                                ),
                                style: number,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.spacing8),
                          const ExcludeSemantics(
                            child: KairoMascot(mood: MascotMood.sad, size: 168),
                          ),
                          const SizedBox(height: AppSpacing.spacing16),
                          Text(
                            l10n.streakLostTitle,
                            textAlign: TextAlign.center,
                            style: type.title1.copyWith(color: colors.onInk),
                          ),
                          const SizedBox(height: AppSpacing.spacing8),
                          Text(
                            l10n.streakLostBody(widget.lost),
                            textAlign: TextAlign.center,
                            style: type.bodyMultiline.copyWith(
                              color: colors.onInkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.spacing24,
                  AppSpacing.spacing16,
                  AppSpacing.spacing24,
                  AppSpacing.spacing16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Pill(
                      label: l10n.streakLostStart,
                      background: colors.lime,
                      foreground: colors.onLime,
                      onPressed: () => _then(widget.onStart),
                    ),
                    const SizedBox(height: AppSpacing.spacing8),
                    _Pill(
                      label: l10n.streakSeeMine,
                      background: Colors.transparent,
                      foreground: colors.onInk,
                      onPressed: () => _then(widget.onOpenStreak),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The flame outline in grey with a wisp of smoke drifting up and fading.
class _SmokingFlame extends StatelessWidget {
  const _SmokingFlame({required this.smoke, required this.color});

  final Animation<double> smoke;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      height: 108,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Icon(CupertinoIcons.flame, size: 64, color: color),
          Positioned(
            top: 0,
            child: AnimatedBuilder(
              animation: smoke,
              builder: (context, _) {
                final t = smoke.value;
                return Opacity(
                  opacity: (1 - t) * 0.8,
                  child: Transform.translate(
                    offset: Offset(0, 10 - 14 * t),
                    child: CustomPaint(
                      size: const Size(28, 40),
                      painter: _WispPainter(color),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _WispPainter extends CustomPainter {
  _WispPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w / 2, h)
      ..cubicTo(w * 0.1, h * 0.75, w * 0.9, h * 0.55, w / 2, h * 0.4)
      ..cubicTo(w * 0.1, h * 0.25, w * 0.75, h * 0.1, w / 2, 0);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_WispPainter old) => old.color != color;
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.background,
    required this.foreground,
    required this.onPressed,
  });

  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: Pressable(
        onPressed: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.spacing24,
            vertical: AppSpacing.spacing12,
          ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: context.typography.headline.copyWith(color: foreground),
          ),
        ),
      ),
    );
  }
}
