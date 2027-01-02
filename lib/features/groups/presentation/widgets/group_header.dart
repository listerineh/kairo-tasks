import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../social/presentation/widgets/person_avatar.dart';
import '../../domain/entities/group.dart';

/// The name of the group and its faces, on `ink`.
class GroupHeader extends StatelessWidget {
  const GroupHeader({
    required this.detail,
    required this.onBack,
    required this.onMore,
    required this.onInvite,
    super.key,
  });

  final GroupDetail detail;
  final VoidCallback onBack;

  /// Null while offline.
  final VoidCallback? onMore;

  /// Null for who cannot invite.
  final VoidCallback? onInvite;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final type = context.typography;
    final group = detail.group;
    Widget icon(IconData icon, String label, VoidCallback? onPressed) =>
        IconButton(
          tooltip: label,
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
          onPressed: onPressed,
          icon: Icon(
            icon,
            size: 22,
            color: onPressed == null ? colors.onInkSecondary : colors.onInk,
          ),
        );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Container(
        decoration: BoxDecoration(
          color: colors.ink,
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(AppSpacing.radiusHero),
          ),
        ),
        padding: EdgeInsets.only(
          top: MediaQuery.paddingOf(context).top + AppSpacing.spacing8,
          bottom: AppSpacing.spacing24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              // The icons bring their own space.
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.spacing4,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  icon(
                    CupertinoIcons.chevron_back,
                    MaterialLocalizations.of(context).backButtonTooltip,
                    onBack,
                  ),
                  icon(
                    CupertinoIcons.ellipsis,
                    l10n.moreOptionsFor(group.name),
                    onMore,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenMargin,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: AppSpacing.spacing24),
                  Semantics(
                    // Apart from the button: one node would read it all as one.
                    container: true,
                    header: true,
                    child: Text(
                      group.name,
                      style: type.largeTitle.copyWith(
                        color: colors.onInk,
                        fontSize: group.name.length > 14 ? 32 : 44,
                        height: 1.15,
                      ),
                    ),
                  ),
                  Text(
                    l10n.groupPeople(group.people),
                    style: type.subheadline.copyWith(
                      color: colors.onInkSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spacing20),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      runSpacing: AppSpacing.spacing12,
                      children: [
                        _Faces(members: detail.members),
                        if (onInvite != null)
                          Semantics(
                            container: true,
                            child: KairoButton(
                              label: l10n.groupInvite,
                              icon: CupertinoIcons.plus,
                              variant: KairoButtonVariant.accent,
                              onPressed: onInvite,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The first faces, over each other. The list below says who they are.
class _Faces extends StatelessWidget {
  const _Faces({required this.members});

  final List<GroupMember> members;

  static const _shown = 4;
  static const _size = 48.0;
  static const _step = 38.0;
  static const _ring = 3.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final known = [
      for (final m in members)
        if (!m.blocked) m,
    ];
    // "+1" would take the room of the face it stands for.
    final faces = known.length <= _shown + 1 ? known : known.sublist(0, _shown);
    final more = known.length - faces.length;
    final circles = [
      for (final m in faces)
        PersonAvatar(
          id: m.id,
          name: m.name,
          imageUrl: m.avatarUrl,
          color: m.color,
          size: _size,
        ),
      if (more > 0)
        Container(
          width: _size,
          height: _size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              colors.onInk.withValues(alpha: 0.16),
              colors.ink,
            ),
            shape: BoxShape.circle,
          ),
          child: Text(
            '+$more',
            textScaler: TextScaler.noScaling,
            style: context.typography.subheadline.copyWith(
              color: colors.onInk,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
    ];
    return ExcludeSemantics(
      child: SizedBox(
        height: _size + _ring * 2,
        width: _step * (circles.length - 1) + _size + _ring * 2,
        child: Stack(
          children: [
            for (final (i, circle) in circles.indexed)
              PositionedDirectional(
                start: _step * i - _ring,
                child: Container(
                  padding: const EdgeInsets.all(_ring),
                  decoration: BoxDecoration(
                    color: colors.ink,
                    shape: BoxShape.circle,
                  ),
                  child: circle,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
