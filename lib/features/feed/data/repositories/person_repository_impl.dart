import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/cache/json_cache.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/guard_remote.dart';
import '../../../../core/session/current_user.dart';
import '../../../photos/domain/repositories/photo_repository.dart';
import '../../domain/entities/feed_item.dart';
import '../../domain/entities/reaction.dart';
import '../../domain/repositories/feed_repository.dart';
import '../../domain/repositories/person_repository.dart';
import '../datasources/person_remote_datasource.dart';
import '../datasources/reaction_outbox.dart';
import '../models/feed_row.dart';
import '../models/person_row.dart';

@LazySingleton(as: PersonRepository)
class PersonRepositoryImpl implements PersonRepository {
  PersonRepositoryImpl(
    this._remote,
    this._user,
    this._cache,
    this._photos,
    this._outbox,
    this._feed,
  );

  final PersonRemoteDataSource _remote;
  final CurrentUser _user;
  final JsonCache _cache;
  final PhotoRepository _photos;
  final ReactionOutbox _outbox;
  final FeedRepository _feed;

  /// The ids of the stored profiles, the last opened first.
  static const _keptKey = 'people';
  static String _key(String id) => 'person:$id';

  /// Bumped by [forgetStored], so an answer asked for before it is not kept.
  int _forgotten = 0;

  /// The stored copies are read and written back by more than one hand.
  Future<void> _lock = Future.value();

  Future<T> _locked<T>(Future<T> Function() body) {
    final result = _lock.then((_) => body());
    _lock = result.then((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  Future<PersonPage?> stored(String id) async {
    final me = _user.id;
    if (me == null) return null;
    final answer = await _cache.read(me, _key(id));
    if (answer is! Map<String, dynamic>) return null;
    return personPageFrom(
      _withMine(answer, await _outbox.read(me)),
      me: me,
      limit: FeedRepository.pageSize,
    );
  }

  @override
  Future<Either<Failure, PersonPage?>> page(String id, {FeedCursor? after}) =>
      _ask((me) async {
        final asked = _forgotten;
        const limit = FeedRepository.pageSize;
        final waiting = await _outbox.read(me);
        final answer = await guardRemote(() => _remote.page(id, after, limit));
        if (answer == null) {
          await _locked(() => _forget(me, id));
          return null;
        }
        final mine = _withMine(answer, waiting);
        if (after == null) {
          await _locked(() async {
            if (asked == _forgotten) await _keep(me, id, mine);
          });
        }
        final page = personPageFrom(mine, me: me, limit: limit);
        await _prepare(page.activity.items);
        return page;
      });

  @override
  Future<Either<Failure, FeedPage?>> photos(String id, {FeedCursor? after}) =>
      _ask((me) async {
        const limit = PersonRepository.photosPage;
        final rows = await guardRemote(() => _remote.photos(id, after, limit));
        if (rows == null) return null;
        final page = feedPageFrom(jsonRows(rows), me: me, limit: limit);
        await _prepare(page.items);
        return page;
      });

  @override
  Future<void> react(
    String id,
    ReactionTarget target,
    ReactionKind? kind,
  ) async {
    final me = _user.id;
    if (me == null) return;
    await _locked(() async {
      final answer = await _cache.read(me, _key(id));
      if (answer is! Map<String, dynamic>) return;
      await _cache.write(
        me,
        _key(id),
        _withMine(answer, {targetKey(target): kind?.name}),
      );
    });
    await _feed.react(target, kind);
  }

  @override
  Future<void> forgetStored() async {
    _forgotten++;
    final me = _user.id;
    if (me == null) return;
    await _locked(() async {
      for (final id in await _kept(me)) {
        await _cache.write(me, _key(id), null);
      }
      await _cache.write(me, _keptKey, null);
    });
  }

  Future<Either<Failure, T>> _ask<T>(Future<T> Function(String me) body) async {
    final me = _user.id;
    if (me == null) return const Left(AuthFailure(message: 'Not signed in'));
    try {
      return Right(await body(me));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    }
  }

  Future<List<String>> _kept(String me) async {
    final ids = await _cache.read(me, _keptKey);
    return ids is List ? ids.cast<String>() : [];
  }

  Future<void> _keep(String me, String id, Map<String, dynamic> answer) async {
    // Mine never leaves to make room.
    final ids = [
      if (id != me) id,
      for (final other in await _kept(me))
        if (other != id && other != me) other,
    ];
    for (final old in ids.skip(PersonRepository.keptProfiles)) {
      await _cache.write(me, _key(old), null);
    }
    await _cache.write(me, _key(id), answer);
    await _cache.write(me, _keptKey, [
      me,
      ...ids.take(PersonRepository.keptProfiles),
    ]);
  }

  Future<void> _forget(String me, String id) async {
    await _cache.write(me, _key(id), null);
    await _cache.write(me, _keptKey, [
      for (final other in await _kept(me))
        if (other != id) other,
    ]);
  }

  /// [answer] with my reactions from [chosen], which the server may not have.
  static Map<String, dynamic> _withMine(
    Map<String, dynamic> answer,
    Map<String, String?> chosen,
  ) => {...answer, 'items': withMyReactions(jsonRows(answer['items']), chosen)};

  /// All the links of a page in one call, before its images ask for them.
  Future<void> _prepare(List<FeedItem> items) => _photos.prepareSources([
    for (final item in items)
      if (item case TaskItem(:final photo?)) photo.path,
  ]);
}
