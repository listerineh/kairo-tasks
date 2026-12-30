import 'package:equatable/equatable.dart';

/// The five muted tones a goal can wear (the calendar's, `design.md`).
enum GoalTone { sage, blue, clay, iris, sand }

/// A personal goal: a result that a set of tasks works toward.
///
/// Progress is not stored: it comes from the tasks whose `goalId` is [id]
/// (`progressOf`). [completedAt] is set when the last task is done and
/// cleared if one reopens.
class Goal extends Equatable {
  const Goal({
    required this.id,
    required this.ownerId,
    required this.title,
    required this.createdAt,
    this.description,
    this.dueDate,
    this.tone = GoalTone.sage,
    this.completedAt,
    this.archivedAt,
    this.updatedAt,
  });

  final String id;
  final String ownerId;
  final String title;
  final String? description;

  /// A day, without time.
  final DateTime? dueDate;
  final GoalTone tone;
  final DateTime? completedAt;
  final DateTime? archivedAt;
  final DateTime createdAt;
  final DateTime? updatedAt;

  bool get isArchived => archivedAt != null;
  bool get isAchieved => completedAt != null;
  bool get isActive => !isArchived && !isAchieved;

  @override
  List<Object?> get props => [
    id,
    ownerId,
    title,
    description,
    dueDate,
    tone,
    completedAt,
    archivedAt,
    createdAt,
    updatedAt,
  ];
}

/// The fields a user edits when creating or changing a goal.
class GoalDraft extends Equatable {
  const GoalDraft({
    required this.title,
    this.description,
    this.dueDate,
    this.tone = GoalTone.sage,
  });

  final String title;
  final String? description;
  final DateTime? dueDate;
  final GoalTone tone;

  @override
  List<Object?> get props => [title, description, dueDate, tone];
}
