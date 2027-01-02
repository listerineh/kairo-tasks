import 'package:equatable/equatable.dart';

import '../../../photos/domain/entities/task_photo.dart';
import 'reaction.dart';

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
    this.reactions = const CardReactions(),
  });

  final String id;
  final FeedActor actor;

  /// When, in local time. On a [DayItem] it is rounded to the hour, only to
  /// put it in order.
  final DateTime at;

  /// The person's own day it counts for.
  final DateTime day;
  final CardReactions reactions;

  /// What a reaction to this card belongs to.
  ReactionTarget get target => ActivityTarget(id);

  /// The same card with these reactions.
  FeedItem withReactions(CardReactions reactions);

  @override
  List<Object?> get props => [id, actor, at, day, reactions];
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
    super.reactions,
  });

  final String title;
  final String? goalTitle;

  /// Only when I can open the task.
  final String? taskId;
  final TaskPhoto? photo;

  @override
  TaskItem withReactions(CardReactions reactions) => TaskItem(
    id: id,
    actor: actor,
    at: at,
    day: day,
    title: title,
    goalTitle: goalTitle,
    taskId: taskId,
    photo: photo,
    reactions: reactions,
  );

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
    super.reactions,
  });

  final String title;

  @override
  GoalItem withReactions(CardReactions reactions) => GoalItem(
    id: id,
    actor: actor,
    at: at,
    day: day,
    title: title,
    reactions: reactions,
  );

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
    super.reactions,
  });

  final int days;

  @override
  StreakItem withReactions(CardReactions reactions) => StreakItem(
    id: id,
    actor: actor,
    at: at,
    day: day,
    days: days,
    reactions: reactions,
  );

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
    super.reactions,
  });

  final int tasks;
  final int goals;

  @override
  ReactionTarget get target => DayTarget(actor.id, day);

  @override
  DayItem withReactions(CardReactions reactions) => DayItem(
    id: id,
    actor: actor,
    at: at,
    day: day,
    tasks: tasks,
    goals: goals,
    reactions: reactions,
  );

  @override
  List<Object?> get props => [...super.props, tasks, goals];
}
