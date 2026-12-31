import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../social/presentation/widgets/person_avatar.dart';
import '../../domain/entities/app_notification.dart';

/// Who did it, with a small symbol of what; the symbol alone when nobody
/// did (streak, system).
class NotificationAvatar extends StatelessWidget {
  const NotificationAvatar({
    required this.notification,
    required this.icon,
    super.key,
  });

  final AppNotification notification;
  final IconData icon;

  static const double size = 44;
  static const double _badge = 20;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final actor = notification.actor;
    if (actor == null) {
      return ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.tintSoft,
          ),
          child: Icon(icon, size: 22, color: colors.tint),
        ),
      );
    }
    // The title says the name already.
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size + 4,
        child: Stack(
          children: [
            PersonAvatar(
              id: actor.id,
              name: actor.name,
              imageUrl: actor.photo,
              size: size,
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: _badge,
                height: _badge,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.ink,
                  border: Border.all(color: colors.surface, width: 2),
                ),
                child: Icon(icon, size: 10, color: colors.onInk),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
