import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/kairo_card.dart';
import '../../../../core/widgets/pressable.dart';
import '../../domain/entities/friend.dart';
import 'person_avatar.dart';

/// Friends in a horizontal row of avatars on a white card. Tapping one opens
/// their sheet. A friend in a focus round carries a quiet "En foco" mark
/// with the minutes left (lime on ink).
class FriendsStrip extends StatelessWidget {
  const FriendsStrip({
    required this.friends,
    required this.onOpen,
    this.focusing = const {},
    super.key,
  });

  final List<Friend> friends;
  final ValueChanged<Friend> onOpen;

  /// Friend id → minutes left in their focus round.
  final Map<String, int> focusing;

  @override
  Widget build(BuildContext context) {
    // Names stay one line; past 1.3x the strip would need a second row.
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    return KairoCard(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: scaler),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final f in friends)
                _FriendTile(
                  friend: f,
                  focusMinutes: focusing[f.id],
                  onTap: () => onOpen(f),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FriendTile extends StatelessWidget {
  const _FriendTile({
    required this.friend,
    required this.onTap,
    this.focusMinutes,
  });

  final Friend friend;
  final VoidCallback onTap;
  final int? focusMinutes;

  @override
  Widget build(BuildContext context) {
    final name = friend.displayName?.trim().isNotEmpty ?? false
        ? friend.displayName!.trim().split(RegExp(r'\s+')).first
        : friend.name;
    final minutes = focusMinutes;
    final avatar = PersonAvatar(
      id: friend.id,
      name: friend.name,
      imageUrl: friend.avatarUrl,
      color: friend.color,
      size: 54,
    );
    return Semantics(
      button: true,
      label: minutes == null
          ? friend.name
          : context.l10n.friendFocusing(friend.name, minutes),
      excludeSemantics: true,
      child: Pressable(
        onPressed: onTap,
        child: SizedBox(
          width: 74,
          child: Column(
            children: [
              if (minutes == null)
                avatar
              else
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.bottomCenter,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: avatar,
                    ),
                    const _FocusBadge(),
                  ],
                ),
              const SizedBox(height: 6),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.typography.footnote.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (minutes != null)
                Text(
                  context.l10n.focusMinutesLeft(minutes),
                  maxLines: 1,
                  style: context.typography.caption1.copyWith(
                    color: context.appColors.labelSecondary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "En foco" on the avatar's lower edge: lime on the one ink surface.
class _FocusBadge extends StatelessWidget {
  const _FocusBadge();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    // Never wider than the tile: at large text it shrinks instead of
    // clipping.
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 72),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: colors.ink,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: colors.surface, width: 1.5),
          ),
          child: Text(
            context.l10n.focusBadge,
            maxLines: 1,
            style: context.typography.caption1.copyWith(
              color: colors.lime,
              fontSize: 10,
              height: 1.35,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}
