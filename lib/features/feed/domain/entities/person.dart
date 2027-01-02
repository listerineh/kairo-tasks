import 'package:equatable/equatable.dart';

import 'feed_item.dart';

/// What a profile says above its activity
/// (docs/specs/groups-goals/SPEC-social-profile.md).
class Person extends Equatable {
  const Person({
    required this.streak,
    required this.weekTasks,
    required this.activity,
  });

  final int streak;
  final int weekTasks;
  final PersonActivity activity;

  @override
  List<Object?> get props => [streak, weekTasks, activity];
}

/// How much of someone's activity I receive.
sealed class PersonActivity extends Equatable {
  const PersonActivity();
}

/// Their days, and which photos I may see.
final class SharedActivity extends PersonActivity {
  const SharedActivity({
    required this.today,
    required this.week,
    this.photos = 0,
    this.lastPhotos = const [],
  });

  /// Theirs: it may not be mine yet.
  final DateTime today;

  /// Monday to Sunday.
  final List<WeekDay> week;

  /// How many there are, and the last three.
  final int photos;
  final List<TaskItem> lastPhotos;

  @override
  List<Object?> get props => [today, week, photos, lastPhotos];
}

/// They share nothing else.
final class TotalsOnly extends PersonActivity {
  const TotalsOnly();

  @override
  List<Object?> get props => [];
}

class WeekDay extends Equatable {
  const WeekDay(this.day, this.tasks);

  final DateTime day;
  final int tasks;

  @override
  List<Object?> get props => [day, tasks];
}
