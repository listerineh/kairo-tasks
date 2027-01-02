import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';

import '../../../../app/theme/app_motion.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/kairo_card.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../../generated/app_localizations.dart';
import '../../domain/entities/reaction.dart';
import 'reaction_face.dart';
import 'reaction_tray.dart';

/// The foot of a card of the Muro: who reacted, and my own reaction
/// (docs/specs/groups-goals/SPEC-reactions.md).
class ReactionBar extends StatelessWidget {
  const ReactionBar({
    required this.reactions,
    this.onReact,
    this.onReactors,
    this.onInk = false,
    super.key,
  });

  final CardReactions reactions;

  /// Null on my own cards: there is no button.
  final ValueChanged<ReactionKind?>? onReact;

  /// Opens who reacted.
  final VoidCallback? onReactors;

  /// Whether the card is the dark one.
  final bool onInk;

  @override
  Widget build(BuildContext context) {
    final line = reactions.isEmpty
        ? null
        : _Line(reactions: reactions, onTap: onReactors, onInk: onInk);
    final button = onReact == null
        ? null
        : ReactionButton(mine: reactions.mine, onReact: onReact!, onInk: onInk);
    if (line == null || button == null) {
      return Align(
        alignment: button == null
            ? AlignmentDirectional.centerStart
            : AlignmentDirectional.centerEnd,
        child: line ?? button,
      );
    }
    // With large text the button goes under the line.
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.spacing8,
      children: [line, button],
    );
  }
}

/// "Luis y 3 más": the names I know, the rest as a number.
String reactionLine(AppLocalizations l10n, CardReactions r) {
  if (r.mine != null) {
    return r.others == 0 ? l10n.feedYou : l10n.reactYouAnd(r.others);
  }
  return switch (r.name) {
    null => l10n.reactPeople(r.others),
    final name when r.others == 1 => name,
    final name => l10n.reactNameAnd(r.others - 1, name),
  };
}

class _Line extends StatelessWidget {
  const _Line({required this.reactions, required this.onInk, this.onTap});

  final CardReactions reactions;
  final bool onInk;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final text = reactionLine(l10n, reactions);
    return Semantics(
      container: true,
      button: true,
      label: l10n.reactLineLabel(text),
      onTap: onTap,
      excludeSemantics: true,
      child: Pressable(
        onPressed: onTap,
        pressedScale: 0.98,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ReactionPile(reactions.shown, onInk: onInk),
              const SizedBox(width: AppSpacing.spacing8),
              Flexible(
                child: Text(
                  text,
                  style: context.typography.footnote.copyWith(
                    color: onInk
                        ? colors.onInkSecondary
                        : colors.labelSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tap leaves a paw or takes mine back; holding opens the five, to slide
/// to one or to let go and tap it.
class ReactionButton extends StatefulWidget {
  const ReactionButton({
    required this.mine,
    required this.onReact,
    this.onInk = false,
    super.key,
  });

  final ReactionKind? mine;
  final ValueChanged<ReactionKind?> onReact;
  final bool onInk;

  @override
  State<ReactionButton> createState() => _ReactionButtonState();
}

class _ReactionButtonState extends State<ReactionButton> {
  final _tray = OverlayPortalController();
  bool _down = false;
  ReactionKind? _hovered;
  Rect _card = Rect.zero;
  double _radius = 0;
  late ReactionTrayLayout _layout;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Another tab came to the front.
    if (!TickerMode.valuesOf(context).enabled && _tray.isShowing) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _close());
    }
  }

  void _choose(ReactionKind? kind) {
    _close();
    unawaited(registeredHaptics?.completed());
    if (kind != widget.mine) widget.onReact(kind);
  }

  void _toggle() => _choose(widget.mine == null ? ReactionKind.paw : null);

  void _open() {
    final overlay =
        Overlay.of(context, rootOverlay: true).context.findRenderObject()!
            as RenderBox;
    final card = context.findAncestorWidgetOfExactType<KairoCard>();
    var box = context.findRenderObject()! as RenderBox;
    context.visitAncestorElements((element) {
      if (element.widget is! KairoCard) return true;
      box = element.findRenderObject()! as RenderBox;
      return false;
    });
    _card = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
    _radius = card?.style == KairoCardStyle.ink
        ? AppSpacing.radiusHero
        : AppSpacing.radiusTile;
    _layout = ReactionTrayLayout.beside(
      _card,
      overlay.size,
      MediaQuery.viewPaddingOf(context),
    );
    unawaited(registeredHaptics?.selection());
    setState(() {
      _down = false;
      _hovered = null;
      _tray.show();
    });
  }

  void _close() {
    if (!mounted || !_tray.isShowing) return;
    setState(_tray.hide);
  }

  void _slide(Offset point) {
    final kind = _layout.at(point);
    if (kind == _hovered) return;
    if (kind != null) unawaited(registeredHaptics?.selection());
    setState(() => _hovered = kind);
  }

  /// Let go over one: that one. Elsewhere the tray waits for a tap.
  void _drop() {
    if (_hovered case final kind?) _choose(kind);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final mine = widget.mine;
    return PopScope(
      canPop: !_tray.isShowing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: OverlayPortal(
        controller: _tray,
        overlayLocation: OverlayChildLocation.rootOverlay,
        overlayChildBuilder: (context) => ReactionTray(
          layout: _layout,
          card: _card,
          cardRadius: _radius,
          hovered: _hovered,
          mine: mine,
          onChosen: _choose,
          onClose: _close,
        ),
        child: Semantics(
          container: true,
          button: true,
          label: mine == null
              ? l10n.react
              : l10n.reactMine(reactionLabel(l10n, mine)),
          hint: mine == null ? l10n.reactHint : l10n.reactRemoveHint,
          onTap: _toggle,
          customSemanticsActions: {
            for (final kind in ReactionKind.values)
              if (kind != mine)
                CustomSemanticsAction(label: reactionLabel(l10n, kind)): () =>
                    _choose(kind),
          },
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => _down = true),
            onTapUp: (_) => setState(() => _down = false),
            onTapCancel: () => setState(() => _down = false),
            onTap: _toggle,
            onLongPressStart: (_) => _open(),
            onLongPressMoveUpdate: (d) => _slide(d.globalPosition),
            onLongPressEnd: (_) => _drop(),
            child: _face(context),
          ),
        ),
      ),
    );
  }

  Widget _face(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final motion = context.motion;
    final mine = widget.mine;
    final text = widget.onInk ? colors.onInk : colors.tint;
    return AnimatedScale(
      scale: _down && !motion.reduced ? 0.95 : 1,
      duration: motion.duration(KairoSpring.snappy),
      curve: motion.curve(KairoSpring.snappy),
      child: Container(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spacing12,
          vertical: AppSpacing.spacing8,
        ),
        decoration: BoxDecoration(
          color: widget.onInk
              ? colors.onInk.withValues(alpha: 0.12)
              : colors.tintSoft,
          borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSwitcher(
              duration: motion.duration(KairoSpring.bouncy),
              switchInCurve: motion.curve(KairoSpring.bouncy),
              switchOutCurve: const Threshold(0),
              transitionBuilder: (child, t) => motion.reduced
                  ? FadeTransition(opacity: t, child: child)
                  : ScaleTransition(scale: t, child: child),
              child: SizedBox.square(
                key: ValueKey(mine),
                dimension: 26,
                child: mine == null
                    ? Icon(CupertinoIcons.paw, size: 20, color: text)
                    : ReactionFace(mine, size: 26, onInk: widget.onInk),
              ),
            ),
            const SizedBox(width: AppSpacing.spacing8),
            Flexible(
              child: Text(
                reactionLabel(l10n, mine ?? ReactionKind.paw),
                style: context.typography.subheadline.copyWith(
                  color: text,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
