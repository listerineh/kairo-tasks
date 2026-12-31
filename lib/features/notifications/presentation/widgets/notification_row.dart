import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/swipe_actions.dart';
import '../../domain/entities/app_notification.dart';
import '../notification_copy.dart';
import 'notification_avatar.dart';

/// One notification of the inbox: tap opens it, swipe marks it read.
class NotificationRow extends StatelessWidget {
  const NotificationRow({
    required this.notification,
    required this.now,
    required this.onOpen,
    required this.onMarkRead,
    super.key,
  });

  final AppNotification notification;
  final DateTime now;
  final VoidCallback onOpen;
  final VoidCallback onMarkRead;

  /// Where the hairline under a row starts: at the title.
  static const double separatorInset =
      AppSpacing.spacing12 + NotificationAvatar.size + 4 + AppSpacing.spacing12;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final type = context.typography;
    final copy = notificationCopy(l10n, notification);
    final time = notificationTime(l10n, notification.createdAt, now);
    final unread = !notification.read;

    final row = Semantics(
      button: true,
      label: [
        if (unread) l10n.notifUnread,
        copy.title,
        copy.body,
        time,
      ].join(', '),
      excludeSemantics: true,
      onTap: onOpen,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.spacing12),
          child: Row(
            children: [
              SizedBox(
                width: NotificationAvatar.size + 4,
                child: NotificationAvatar(
                  notification: notification,
                  icon: copy.icon,
                ),
              ),
              const SizedBox(width: AppSpacing.spacing12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      copy.title,
                      style: type.body.copyWith(
                        color: colors.label,
                        fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    Text(
                      copy.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: type.subheadline.copyWith(
                        color: colors.labelSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.spacing8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    time,
                    style: type.footnote.copyWith(color: colors.labelSecondary),
                  ),
                  const SizedBox(height: AppSpacing.spacing8),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: unread ? colors.tint : Colors.transparent,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    return SwipeActions(
      trailing: [
        if (unread)
          SwipeAction(
            icon: CupertinoIcons.envelope_open,
            label: l10n.notifMarkRead,
            color: colors.tint,
            onTriggered: onMarkRead,
          ),
      ],
      child: Material(color: colors.surface, child: row),
    );
  }
}
