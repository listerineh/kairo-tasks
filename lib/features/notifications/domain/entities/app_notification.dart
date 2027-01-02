import 'package:equatable/equatable.dart';

import '../notification_type.dart';

/// Who did what a notification tells.
class NotificationActor extends Equatable {
  const NotificationActor({required this.id, required this.name, this.photo});

  final String id;
  final String name;
  final String? photo;

  @override
  List<Object?> get props => [id, name, photo];
}

/// One row of the inbox.
class AppNotification extends Equatable {
  const AppNotification({
    required this.id,
    required this.type,
    required this.createdAt,
    this.actor,
    this.taskId,
    this.taskTitle,
    this.groupId,
    this.groupName,
    this.days,
    this.count = 1,
    this.read = false,
  });

  final String id;
  final NotificationType type;

  /// When it last happened: a repeat moves it to the top.
  final DateTime createdAt;
  final NotificationActor? actor;
  final String? taskId;

  /// The task's title when it happened.
  final String? taskTitle;

  final String? groupId;

  /// The group's name when it happened.
  final String? groupName;

  /// The streak length of a milestone.
  final int? days;

  /// How many times it happened while unread.
  final int count;
  final bool read;

  @override
  List<Object?> get props => [
    id,
    type,
    createdAt,
    actor,
    taskId,
    taskTitle,
    groupId,
    groupName,
    days,
    count,
    read,
  ];
}
