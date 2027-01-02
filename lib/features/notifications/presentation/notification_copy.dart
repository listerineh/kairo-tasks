import 'package:flutter/cupertino.dart';
import 'package:intl/intl.dart';

import '../../../generated/app_localizations.dart';
import '../domain/entities/app_notification.dart';
import '../domain/entities/notification_settings.dart';
import '../domain/notification_type.dart';

/// What a notification says and the symbol it wears, in the inbox and in
/// the banner. The same words as the push (`push/templates.ts`).
({String title, String body, IconData icon}) notificationCopy(
  AppLocalizations l10n,
  AppNotification n,
) {
  final who = n.actor?.name ?? '';
  final name = who.isEmpty ? l10n.notifSomeone : who;
  final task = n.taskTitle ?? l10n.notifATask;
  return switch (n.type) {
    NotificationType.friendRequest => (
      title: l10n.notifFriendRequest(name),
      body: l10n.notifFriendRequestBody,
      icon: CupertinoIcons.person_add_solid,
    ),
    NotificationType.friendAccepted => (
      title: l10n.notifFriendAccepted(name),
      body: l10n.notifFriendAcceptedBody,
      icon: CupertinoIcons.person_2_fill,
    ),
    NotificationType.nudge => (
      title: l10n.notifNudge(name, n.count),
      body: task,
      icon: CupertinoIcons.hand_raised_fill,
    ),
    NotificationType.reaction => (
      title: l10n.notifReaction(n.count, n.count - 1, name),
      body: switch (n.days) {
        final days? => l10n.notifReactionStreak(days),
        null => n.taskTitle ?? l10n.notifReactionDay,
      },
      icon: CupertinoIcons.paw,
    ),
    NotificationType.groupInvite => (
      title: l10n.notifGroupInvite(name),
      body: n.groupName ?? '',
      icon: CupertinoIcons.person_3_fill,
    ),
    NotificationType.groupJoined => (
      title: l10n.notifGroupJoined(name),
      body: n.groupName ?? '',
      icon: CupertinoIcons.person_3_fill,
    ),
    NotificationType.groupOwner => (
      title: l10n.notifGroupOwner,
      body: n.groupName ?? '',
      icon: CupertinoIcons.person_3_fill,
    ),
    NotificationType.taskShared => (
      title: l10n.notifTaskShared(name),
      body: task,
      icon: CupertinoIcons.person_crop_circle_badge_plus,
    ),
    NotificationType.taskCompleted => (
      title: l10n.notifTaskCompleted(name),
      body: task,
      icon: CupertinoIcons.checkmark_alt,
    ),
    NotificationType.taskEdited => (
      title: l10n.notifTaskEdited(name),
      body: task,
      icon: CupertinoIcons.pencil,
    ),
    NotificationType.taskUnshared => (
      title: l10n.notifTaskUnshared(name),
      body: task,
      icon: CupertinoIcons.minus,
    ),
    NotificationType.streakMilestone => (
      title: l10n.notifMilestone(n.days ?? 0),
      body: l10n.notifMilestoneBody,
      icon: CupertinoIcons.flame_fill,
    ),
    _ => (
      title: 'Kairo',
      body: l10n.notifHiddenBody,
      icon: CupertinoIcons.bell_fill,
    ),
  };
}

/// "5 min", "3 h", then the time on other days of the week, then the date.
String notificationTime(AppLocalizations l10n, DateTime at, DateTime now) {
  final ago = now.difference(at);
  if (ago.inMinutes < 1) return l10n.notifNow;
  if (ago.inMinutes < 60) return l10n.notifMinutes(ago.inMinutes);
  final today = DateTime(now.year, now.month, now.day);
  if (!at.isBefore(today)) return l10n.notifHours(ago.inHours);
  final yesterday = DateTime(now.year, now.month, now.day - 1);
  final locale = l10n.localeName;
  if (!at.isBefore(yesterday)) return DateFormat.jm(locale).format(at);
  if (!at.isBefore(DateTime(now.year, now.month, now.day - 6))) {
    return DateFormat.E(locale).format(at);
  }
  return DateFormat.MMMd(locale).format(at);
}

/// The inbox in sections: today, yesterday, this week, earlier. Empty ones
/// are left out.
List<({String title, List<AppNotification> items})> notificationSections(
  AppLocalizations l10n,
  List<AppNotification> items,
  DateTime now,
) {
  final today = DateTime(now.year, now.month, now.day);
  final yesterday = DateTime(now.year, now.month, now.day - 1);
  final week = DateTime(now.year, now.month, now.day - 6);
  bool since(AppNotification n, DateTime d) => !n.createdAt.isBefore(d);
  return [
    (title: l10n.today, items: items.where((n) => since(n, today)).toList()),
    (
      title: l10n.yesterday,
      items: items
          .where((n) => since(n, yesterday) && !since(n, today))
          .toList(),
    ),
    (
      title: l10n.thisWeek,
      items: items
          .where((n) => since(n, week) && !since(n, yesterday))
          .toList(),
    ),
    (
      title: l10n.notifEarlier,
      items: items.where((n) => !since(n, week)).toList(),
    ),
  ].where((s) => s.items.isNotEmpty).toList();
}

String notificationLevelLabel(AppLocalizations l10n, NotificationLevel level) =>
    switch (level) {
      NotificationLevel.all => l10n.notifLevelAll,
      NotificationLevel.inApp => l10n.notifLevelInApp,
      NotificationLevel.none => l10n.notifLevelNone,
    };
