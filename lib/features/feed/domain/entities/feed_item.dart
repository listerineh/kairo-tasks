import 'package:equatable/equatable.dart';

import '../../../photos/domain/entities/task_photo.dart';

/// Who did it, as the feed names them.
class FeedActor extends Equatable {
  const FeedActor({
    required this.id,
    this.displayName,
    this.username,
    this.avatarUrl,
    this.color,
    this.isMe = false,
  });

  final String id;
  final String? displayName;
  final String? username;
  final String? avatarUrl;
  final String? color;
  final bool isMe;

  /// Best available name: display name, then @username.
  String get name {
    final display = displayName?.trim();
    if (display != null && display.isNotEmpty) return display;
    final user = username?.trim();
    return user == null || user.isEmpty ? '' : '@$user';
  }

  /// The first word of [name], for a sentence.
  String get firstName => name.split(RegExp(r'\s+')).first;

  @override
  List<Object?> get props => [
    id,
    displayName,
    username,
    avatarUrl,
    color,
    isMe,
  ];
}

/// One card of the Muro (docs/specs/groups-goals/SPEC-feed.md). Everything
/// here was already allowed by the server: there is nothing to hide.
sealed class FeedItem extends Equatable {
  const FeedItem({
    required this.id,
    required this.actor,
    required this.at,
    required this.day,
  });

  final String id;
  final FeedActor actor;

  /// When, in local time. On a [DayItem] it is rounded to the hour, only to
  /// put it in order.
  final DateTime at;

  /// The person's own day it counts for.
  final DateTime day;

  @override
  List<Object?> get props => [id, actor, at, day];
}

final class TaskItem extends FeedItem {
  const TaskItem({
    required super.id,
    required super.actor,
    required super.at,
    required super.day,
    required this.title,
    this.goalTitle,
    this.taskId,
    this.photo,
  });

  final String title;
  final String? goalTitle;

  /// Only when I can open the task.
  final String? taskId;
  final TaskPhoto? photo;

  @override
  List<Object?> get props => [...super.props, title, goalTitle, taskId, photo];
}

final class GoalItem extends FeedItem {
  const GoalItem({
    required super.id,
    required super.actor,
    required super.at,
    required super.day,
    required this.title,
  });

  final String title;

  @override
  List<Object?> get props => [...super.props, title];
}

final class StreakItem extends FeedItem {
  const StreakItem({
    required super.id,
    required super.actor,
    required super.at,
    required super.day,
    required this.days,
  });

  final int days;

  @override
  List<Object?> get props => [...super.props, days];
}

/// Only how many, without saying which.
final class DayItem extends FeedItem {
  const DayItem({
    required super.id,
    required super.actor,
    required super.at,
    required super.day,
    required this.tasks,
    required this.goals,
  });

  final int tasks;
  final int goals;

  @override
  List<Object?> get props => [...super.props, tasks, goals];
}
