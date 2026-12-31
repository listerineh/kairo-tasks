import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../../app/theme/app_motion.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../domain/entities/app_notification.dart';
import '../notification_copy.dart';
import 'notification_avatar.dart';

/// Shows each notification that arrives while the app is open, over any
/// screen, in place of a system one. Tap opens it, a swipe up sends it
/// away; it leaves by itself after [visibleFor].
class InAppBannerHost extends StatefulWidget {
  const InAppBannerHost({
    required this.arrivals,
    required this.onOpen,
    required this.child,
    this.isQuiet,
    super.key,
  });

  final Stream<AppNotification> arrivals;
  final void Function(AppNotification) onOpen;

  /// Whether the current screen should not be interrupted (Focus) or
  /// already shows it (the inbox).
  final bool Function()? isQuiet;
  final Widget child;

  static const visibleFor = Duration(seconds: 5);

  @override
  State<InAppBannerHost> createState() => _InAppBannerHostState();
}

class _InAppBannerHostState extends State<InAppBannerHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shown = AnimationController(vsync: this);
  late StreamSubscription<AppNotification> _sub;
  AppNotification? _current;
  Timer? _leave;

  /// How far the finger has pushed it up, in points.
  double _drag = 0;

  StreamSubscription<AppNotification> _listen() =>
      widget.arrivals.listen(_show);

  @override
  void initState() {
    super.initState();
    _sub = _listen();
  }

  @override
  void didUpdateWidget(InAppBannerHost old) {
    super.didUpdateWidget(old);
    if (old.arrivals != widget.arrivals) {
      unawaited(_sub.cancel());
      _sub = _listen();
    }
  }

  @override
  void dispose() {
    unawaited(_sub.cancel());
    _leave?.cancel();
    _shown.dispose();
    super.dispose();
  }

  void _show(AppNotification n) {
    if (!mounted || (widget.isQuiet?.call() ?? false)) return;
    final motion = context.motion;
    setState(() {
      _current = n;
      _drag = 0;
    });
    unawaited(
      _shown.animateTo(
        1,
        duration: motion.duration(KairoSpring.snappy),
        curve: Curves.linear,
      ),
    );
    final copy = notificationCopy(context.l10n, n);
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        '${copy.title}, ${copy.body}',
        Directionality.of(context),
      ),
    );
    _leave?.cancel();
    // With a screen reader there is no hurry: it stays until dismissed.
    if (!MediaQuery.accessibleNavigationOf(context)) {
      _leave = Timer(InAppBannerHost.visibleFor, _hide);
    }
  }

  void _hide() {
    _leave?.cancel();
    if (!mounted) return;
    unawaited(
      _shown
          .animateTo(0, duration: context.motion.duration(KairoSpring.smooth))
          .then((_) {
            if (mounted && _shown.value == 0) setState(() => _current = null);
          }),
    );
  }

  void _onDragUpdate(DragUpdateDetails d) {
    _leave?.cancel();
    // Up follows the finger; down gives a little.
    final next = _drag + d.delta.dy * (_drag > 0 ? 0.2 : 1);
    setState(() => _drag = next.clamp(-200.0, 24.0));
  }

  void _onDragEnd(DragEndDetails d) {
    if (_drag < -24 || (d.primaryVelocity ?? 0) < -300) {
      _hide();
    } else {
      setState(() => _drag = 0);
      _leave = Timer(InAppBannerHost.visibleFor, _hide);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = _current;
    return Stack(
      children: [
        widget.child,
        if (n != null)
          Positioned(
            top: MediaQuery.paddingOf(context).top + AppSpacing.spacing8,
            left: AppSpacing.spacing12,
            right: AppSpacing.spacing12,
            child: AnimatedBuilder(
              animation: _shown,
              builder: (context, child) {
                final motion = context.motion;
                // Reduced motion fades in place.
                if (motion.reduced) {
                  return Opacity(opacity: _shown.value, child: child);
                }
                final t = motion
                    .curve(KairoSpring.snappy)
                    .transform(_shown.value.clamp(0.0, 1.0));
                return FractionalTranslation(
                  translation: Offset(0, -1.6 * (1 - t)),
                  child: Transform.translate(
                    offset: Offset(0, _drag),
                    child: child,
                  ),
                );
              },
              child: GestureDetector(
                onVerticalDragUpdate: _onDragUpdate,
                onVerticalDragEnd: _onDragEnd,
                child: InAppBanner(
                  notification: n,
                  onTap: () {
                    _hide();
                    widget.onOpen(n);
                  },
                  onDismiss: _hide,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The banner card: who, what, and a chevron.
class InAppBanner extends StatelessWidget {
  const InAppBanner({
    required this.notification,
    required this.onTap,
    required this.onDismiss,
    super.key,
  });

  final AppNotification notification;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final type = context.typography;
    final copy = notificationCopy(context.l10n, notification);
    final surface = context.isDarkMode ? colors.surfaceRaised : colors.surface;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
        child: Semantics(
          button: true,
          label: '${copy.title}, ${copy.body}',
          excludeSemantics: true,
          onTap: onTap,
          onDismiss: onDismiss,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x29121417),
                  blurRadius: 28,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.spacing12),
                  child: Row(
                    children: [
                      NotificationAvatar(
                        notification: notification,
                        icon: copy.icon,
                      ),
                      const SizedBox(width: AppSpacing.spacing12),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              copy.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: type.headline.copyWith(
                                color: colors.label,
                              ),
                            ),
                            Text(
                              copy.body,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.subheadline.copyWith(
                                color: colors.labelSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.spacing8),
                      Icon(
                        CupertinoIcons.chevron_forward,
                        size: 16,
                        color: colors.labelTertiary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
