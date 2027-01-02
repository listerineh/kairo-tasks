import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/errors/failures.dart';
import '../entities/person.dart';
import '../entities/reaction.dart';
import 'feed_repository.dart';

/// A page of someone's activity.
class PersonPage extends Equatable {
  const PersonPage(this.activity, {this.person, this.unseen = const {}});

  final FeedPage activity;

  /// Only on the first page.
  final Person? person;

  /// On my own profile, the cards that my friends do not get.
  final Set<String> unseen;

  @override
  List<Object?> get props => [activity, person, unseen];
}

/// My profile and my friends'. An answer of null means that there is none
/// for me, whatever the reason.
abstract class PersonRepository {
  /// The first page kept on this device; null when there is none.
  Future<PersonPage?> stored(String id);

  /// A page of their activity. The first one ([after] null) replaces the
  /// stored one.
  Future<Either<Failure, PersonPage?>> page(String id, {FeedCursor? after});

  /// Their photos, as the achievements they belong to.
  Future<Either<Failure, FeedPage?>> photos(String id, {FeedCursor? after});

  /// As [FeedRepository.react], also on the stored profile of [id].
  Future<void> react(String id, ReactionTarget target, ReactionKind? kind);

  /// Drops every stored profile: who or what I may see has changed.
  Future<void> forgetStored();

  /// How many profiles are kept on this device.
  static const keptProfiles = 20;

  static const photosPage = 30;
}
