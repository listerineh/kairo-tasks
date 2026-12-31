import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/errors/failures.dart';
import '../entities/feed_item.dart';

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

  /// Whether the "share which ones" card was already answered.
  Future<bool> shareHintAnswered();

  Future<void> answerShareHint();

  static const pageSize = 30;
}
