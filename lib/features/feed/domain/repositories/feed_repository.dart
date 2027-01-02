import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/errors/failures.dart';
import '../entities/feed_item.dart';
import '../entities/reaction.dart';

/// Where the next page starts: the last row of this one, as the server
/// wrote it.
class FeedCursor extends Equatable {
  const FeedCursor(this.at, this.id);

  final String at;
  final String id;

  @override
  List<Object?> get props => [at, id];
}

class FeedPage extends Equatable {
  const FeedPage(this.items, {this.next});

  final List<FeedItem> items;

  /// Null on the last page.
  final FeedCursor? next;

  @override
  List<Object?> get props => [items, next];
}

/// What my friends and I did, newest first.
abstract class FeedRepository {
  /// The first page kept on this device; null when there is none.
  Future<FeedPage?> stored();

  /// A page of at most [limit] rows. The first one ([after] null) replaces
  /// the stored one.
  Future<Either<Failure, FeedPage>> page({
    FeedCursor? after,
    int limit = pageSize,
  });

  /// Fires when a friend publishes something, while listened to.
  Stream<void> news();

  /// Drops the stored page: who or what I may see has changed.
  Future<void> forgetStored();

  /// My reaction to a card, or none. It is kept on this device and sent when
  /// there is a connection; the pages already count with it.
  Future<void> react(ReactionTarget target, ReactionKind? kind);

  /// What I choose, from any screen.
  Stream<(ReactionTarget, ReactionKind?)> get reacted;

  /// Who reacted to a card. Needs the network.
  Future<Either<Failure, Reactors>> reactors(ReactionTarget target);

  /// Whether the "share which ones" card was already answered.
  Future<bool> shareHintAnswered();

  Future<void> answerShareHint();

  static const pageSize = 30;
}
