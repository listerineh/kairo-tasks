import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../generated/app_localizations.dart';
import '../../../dashboard/domain/mascot/mascot_mood.dart';
import '../../../dashboard/presentation/widgets/mascot/mascot_painter.dart';
import '../../../dashboard/presentation/widgets/mascot/mascot_pose.dart';
import '../../domain/entities/reaction.dart';

String reactionLabel(AppLocalizations l10n, ReactionKind kind) =>
    switch (kind) {
      ReactionKind.paw => l10n.reactPaw,
      ReactionKind.cheer => l10n.reactCheer,
      ReactionKind.power => l10n.reactPower,
      ReactionKind.love => l10n.reactLove,
      ReactionKind.rest => l10n.reactRest,
    };

/// One reaction in a circle: a paw, a heart or Kairo's face. Decorative: what
/// is next to it says its name.
class ReactionFace extends StatelessWidget {
  const ReactionFace(
    this.kind, {
    required this.size,
    this.onInk = false,
    super.key,
  });

  final ReactionKind kind;
  final double size;

  /// On the dark card, where the paw's own circle would not show.
  final bool onInk;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    Color soft(Color color) =>
        Color.alphaBlend(color.withValues(alpha: 0.18), colors.surface);
    final (ground, child) = switch (kind) {
      ReactionKind.paw => (
        onInk
            ? Color.alphaBlend(colors.onInk.withValues(alpha: 0.16), colors.ink)
            : colors.ink,
        Icon(CupertinoIcons.paw, size: size * 0.56, color: colors.lime),
      ),
      ReactionKind.love => (
        soft(colors.destructive),
        Icon(
          CupertinoIcons.heart_fill,
          size: size * 0.52,
          color: colors.destructive,
        ),
      ),
      ReactionKind.cheer => (
        soft(colors.apricot),
        const CustomPaint(
          painter: _HeadPainter(
            MascotMood.happy,
            Rect.fromLTWH(28, 42, 118, 118),
          ),
        ),
      ),
      ReactionKind.power => (
        soft(colors.apricot),
        const CustomPaint(
          painter: _HeadPainter(
            MascotMood.focused,
            Rect.fromLTWH(29, 68, 115, 115),
          ),
        ),
      ),
      ReactionKind.rest => (
        soft(colors.apricot),
        const CustomPaint(
          painter: _HeadPainter(
            MascotMood.sleeping,
            Rect.fromLTWH(5, 87, 115, 115),
          ),
        ),
      ),
    };
    return ExcludeSemantics(
      child: ClipOval(
        child: ColoredBox(
          color: ground,
          child: SizedBox.square(dimension: size, child: child),
        ),
      ),
    );
  }
}

/// Kairo in [mood], seen only through [window] of his 200 x 200 box.
class _HeadPainter extends CustomPainter {
  const _HeadPainter(this.mood, this.window);

  final MascotMood mood;
  final Rect window;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / window.width;
    canvas
      ..save()
      ..translate(-window.left * scale, -window.top * scale);
    MascotPainter(
      pose: MascotPose.forMood(mood),
      simple: size.shortestSide < 40,
    ).paint(canvas, Size.square(MascotPainter.box * scale));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HeadPainter old) =>
      old.mood != mood || old.window != window;
}

/// Up to three faces, one over the other.
class ReactionPile extends StatelessWidget {
  const ReactionPile(this.kinds, {this.onInk = false, super.key});

  final List<ReactionKind> kinds;

  final bool onInk;

  static const double _face = 26;
  static const double _ring = 2;
  static const double _step = 19;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _face + _ring * 2 + _step * math.max(0, kinds.length - 1),
    height: _face + _ring * 2,
    child: Stack(
      children: [
        for (final (i, kind) in kinds.indexed)
          Positioned(
            left: _step * i,
            child: Container(
              padding: const EdgeInsets.all(_ring),
              decoration: BoxDecoration(
                // The color under them parts one from the next.
                color: onInk
                    ? context.appColors.ink
                    : context.appColors.surface,
                shape: BoxShape.circle,
              ),
              child: ReactionFace(kind, size: _face, onInk: onInk),
            ),
          ),
      ],
    ),
  );
}
