import 'package:flutter/material.dart';

import '../../../../app/theme/app_motion.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../domain/entities/reaction.dart';
import 'reaction_face.dart';

/// Where the five reactions open for a card: under it, or over it when there
/// is no room.
class ReactionTrayLayout {
  const ReactionTrayLayout._(this.rect);

  factory ReactionTrayLayout.beside(Rect card, Size screen, EdgeInsets safe) {
    const margin = AppSpacing.screenMargin;
    final width = (screen.width - margin * 2).clamp(0.0, 420.0);
    final left = (card.center.dx - width / 2).clamp(
      margin,
      screen.width - margin - width,
    );
    final below = card.bottom + AppSpacing.spacing4;
    final fits = below + height <= screen.height - safe.bottom - margin;
    final top = fits
        ? below
        : (card.bottom - _footer - height).clamp(
            safe.top + margin,
            screen.height - height,
          );
    return ReactionTrayLayout._(Rect.fromLTWH(left, top, width, height));
  }

  final Rect rect;

  static const double height = 112;

  /// The row of the button, which the tray never covers.
  static const double _footer = 72;
  static const double _inset = AppSpacing.spacing8;

  /// The reaction under [point], if any. A little lower still counts: the
  /// finger hides what it touches.
  ReactionKind? at(Offset point) {
    final x = point.dx - rect.left - _inset;
    final slot = (rect.width - _inset * 2) / ReactionKind.values.length;
    if (point.dy < rect.top || point.dy > rect.bottom + 48) return null;
    final index = (x / slot).floor();
    return index < 0 || index >= ReactionKind.values.length
        ? null
        : ReactionKind.values[index];
  }
}

/// The five, over a dimmed screen with [card] still lit.
class ReactionTray extends StatelessWidget {
  const ReactionTray({
    required this.layout,
    required this.card,
    required this.cardRadius,
    required this.hovered,
    required this.mine,
    required this.onChosen,
    required this.onClose,
    super.key,
  });

  final ReactionTrayLayout layout;
  final Rect card;
  final double cardRadius;

  /// The one under the finger.
  final ReactionKind? hovered;
  final ReactionKind? mine;
  final ValueChanged<ReactionKind> onChosen;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final motion = context.motion;
    return Stack(
      children: [
        Positioned.fill(
          child: Semantics(
            label: MaterialLocalizations.of(context).modalBarrierDismissLabel,
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onClose,
              child: CustomPaint(
                painter: _DimPainter(
                  RRect.fromRectAndRadius(card, Radius.circular(cardRadius)),
                ),
              ),
            ),
          ),
        ),
        Positioned.fromRect(
          rect: layout.rect,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: motion.duration(KairoSpring.snappy),
            curve: motion.curve(KairoSpring.snappy),
            builder: (context, t, child) => Opacity(
              opacity: t.clamp(0, 1),
              child: Transform.scale(
                scale: motion.reduced ? 1 : 0.9 + 0.1 * t,
                child: child,
              ),
            ),
            child: Material(
              color: colors.surfaceRaised,
              borderRadius: BorderRadius.circular(AppSpacing.radiusHero),
              elevation: 12,
              shadowColor: const Color(0x73121417),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: ReactionTrayLayout._inset,
                ),
                child: Row(
                  children: [
                    for (final kind in ReactionKind.values)
                      Expanded(
                        child: _Choice(
                          kind: kind,
                          lifted: kind == hovered,
                          mine: kind == mine,
                          onTap: () => onChosen(kind),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.kind,
    required this.lifted,
    required this.mine,
    required this.onTap,
  });

  final ReactionKind kind;
  final bool lifted;
  final bool mine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final motion = context.motion;
    final strong = lifted || mine;
    return Semantics(
      button: true,
      selected: mine,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            const SizedBox(height: AppSpacing.spacing12),
            AnimatedSlide(
              offset: Offset(0, lifted && !motion.reduced ? -0.2 : 0),
              duration: motion.duration(KairoSpring.snappy),
              curve: motion.curve(KairoSpring.snappy),
              child: AnimatedScale(
                scale: lifted && !motion.reduced ? 1.24 : 1,
                duration: motion.duration(KairoSpring.snappy),
                curve: motion.curve(KairoSpring.snappy),
                child: ReactionFace(kind, size: 50),
              ),
            ),
            const SizedBox(height: AppSpacing.spacing4),
            Text(
              reactionLabel(context.l10n, kind),
              maxLines: 2,
              textAlign: TextAlign.center,
              // Five in a row: the larger sizes do not fit under a face.
              textScaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: 1.15),
              style: context.typography.caption1.copyWith(
                height: 1.25,
                color: strong
                    ? context.appColors.label
                    : context.appColors.labelSecondary,
                fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DimPainter extends CustomPainter {
  const _DimPainter(this.lit);

  final RRect lit;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(lit),
    Paint()..color = const Color(0x700A0C0E),
  );

  @override
  bool shouldRepaint(_DimPainter old) => old.lit != lit;
}
