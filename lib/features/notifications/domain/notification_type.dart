/// Every notification Kairo has. Mirrors `private.notification_types` and
/// `supabase/functions/push/templates.ts` for the ones the server sends;
/// the local ones are scheduled by this phone.
library;

/// What a person can turn off, and one Android channel each.
enum NotificationCategory {
  tasks,
  social,
  streak,
  focus,

  /// Account and app messages; can't be turned off.
  system;

  String get channelId => 'kairo_$name';
}

enum NotificationType {
  // From the server, kept in the inbox.
  friendRequest('friend_request', NotificationCategory.social),
  friendAccepted('friend_accepted', NotificationCategory.social),
  nudge('nudge', NotificationCategory.social),
  reaction('reaction', NotificationCategory.social),
  groupInvite('group_invite', NotificationCategory.social),
  groupJoined('group_joined', NotificationCategory.social),
  groupOwner('group_owner', NotificationCategory.social),
  taskShared('task_shared', NotificationCategory.tasks),
  taskCompleted('task_completed', NotificationCategory.tasks),
  taskEdited('task_edited', NotificationCategory.tasks),
  taskUnshared('task_unshared', NotificationCategory.tasks),
  streakMilestone('streak_milestone', NotificationCategory.streak),
  system('system', NotificationCategory.system),

  // From this phone.
  taskReminder('task_reminder', NotificationCategory.tasks, local: true),
  morningSummary('morning', NotificationCategory.tasks, local: true),
  inactivity('inactivity', NotificationCategory.tasks, local: true),
  streakClose('streak_close', NotificationCategory.streak, local: true),
  streakLost('streak_lost', NotificationCategory.streak, local: true),
  focusEnd('focus', NotificationCategory.focus, local: true);

  const NotificationType(this.wire, this.category, {this.local = false});

  /// The name in the database, the push data and local payloads.
  final String wire;
  final NotificationCategory category;
  final bool local;

  /// The type called [wire]; one from a newer server reads as [system].
  static NotificationType fromWire(String? wire) =>
      values.where((t) => t.wire == wire).firstOrNull ?? system;
}
