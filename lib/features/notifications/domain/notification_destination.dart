import 'package:equatable/equatable.dart';

import 'notification_type.dart';

/// Where tapping a notification goes.
sealed class NotificationDestination extends Equatable {
  const NotificationDestination();

  /// The place for a notification of [type] about these things.
  factory NotificationDestination.of(
    NotificationType type, {
    String? taskId,
    String? actorId,
    String? groupId,
  }) {
    final task = taskId == null ? null : TaskDestination(taskId);
    return switch (type) {
      NotificationType.nudge ||
      NotificationType.taskShared ||
      NotificationType.taskCompleted ||
      NotificationType.taskEdited =>
        task ?? const PageDestination('/social/friends'),
      NotificationType.taskReminder =>
        task ?? const PageDestination('/dashboard'),
      NotificationType.friendAccepted when actorId != null => FriendDestination(
        actorId,
      ),
      NotificationType.groupJoined || NotificationType.groupOwner
          when groupId != null =>
        PageDestination('/social/group/$groupId'),
      NotificationType.reaction => const PageDestination('/social'),
      // Requests and invitations are the first thing in Amigos.
      NotificationType.friendRequest ||
      NotificationType.friendAccepted ||
      NotificationType.groupInvite ||
      NotificationType.groupJoined ||
      NotificationType.groupOwner ||
      NotificationType.taskUnshared => const PageDestination('/social/friends'),
      NotificationType.streakMilestone ||
      NotificationType.streakClose ||
      NotificationType.streakLost => const PageDestination('/dashboard/streak'),
      NotificationType.focusEnd => const PageDestination('/focus', over: true),
      NotificationType.morningSummary ||
      NotificationType.inactivity => const PageDestination('/dashboard'),
      NotificationType.system => const PageDestination(
        '/notifications',
        over: true,
      ),
    };
  }
}

/// The task's detail.
class TaskDestination extends NotificationDestination {
  const TaskDestination(this.taskId);

  final String taskId;

  @override
  List<Object?> get props => [taskId];
}

/// The friend's sheet, in Amigos.
class FriendDestination extends NotificationDestination {
  const FriendDestination(this.friendId);

  final String friendId;

  @override
  List<Object?> get props => [friendId];
}

class PageDestination extends NotificationDestination {
  const PageDestination(this.path, {this.over = false});

  final String path;

  /// Opens on top of the current screen (it lives outside the tabs).
  final bool over;

  @override
  List<Object?> get props => [path, over];
}
