import 'package:equatable/equatable.dart';

import 'feed_item.dart';

/// The five ways to answer a card (docs/specs/groups-goals/SPEC-reactions.md).
enum ReactionKind {
  paw,
  cheer,
  power,
  love,
  rest;

  /// The reaction the server calls [name]. One that this version does not
  /// know is still a reaction: it reads as a paw.
  static ReactionKind? parse(String? name) =>
      name == null ? null : values.asNameMap()[name] ?? paw;
}

/// What a reaction belongs to.
sealed class ReactionTarget extends Equatable {
  const ReactionTarget();
}

final class ActivityTarget extends ReactionTarget {
  const ActivityTarget(this.activityId);

  final String activityId;

  @override
  List<Object?> get props => [activityId];
}

/// What someone did on a day, when I only see how much.
final class DayTarget extends ReactionTarget {
  const DayTarget(this.actorId, this.day);

  final String actorId;
  final DateTime day;

  @override
  List<Object?> get props => [actorId, day];
}

/// The reactions of a card, as I may see them.
class CardReactions extends Equatable {
  const CardReactions({
    this.mine,
    this.others = 0,
    this.kinds = const [],
    this.name,
  });

  final ReactionKind? mine;

  /// How many people besides me.
  final int others;

  /// The ones they used the most, at most three.
  final List<ReactionKind> kinds;

  /// The last of them that I know.
  final String? name;

  bool get isEmpty => mine == null && others == 0;

  /// At most three, mine first.
  List<ReactionKind> get shown => {?mine, ...kinds}.take(3).toList();

  CardReactions withMine(ReactionKind? kind) =>
      CardReactions(mine: kind, others: others, kinds: kinds, name: name);

  @override
  List<Object?> get props => [mine, others, kinds, name];
}

/// Someone who reacted, and with what.
class Reactor extends Equatable {
  const Reactor(this.person, this.kind);

  final FeedActor person;
  final ReactionKind kind;

  @override
  List<Object?> get props => [person, kind];
}

/// Who reacted to a card: the people I know, and how many [more].
class Reactors extends Equatable {
  const Reactors(this.people, {this.more = 0});

  final List<Reactor> people;
  final int more;

  @override
  List<Object?> get props => [people, more];
}
