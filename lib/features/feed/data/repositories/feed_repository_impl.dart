import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/cache/json_cache.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/guard_remote.dart';
import '../../../../core/network/reachability.dart';
import '../../../../core/services/logger_service.dart';
import '../../../../core/session/current_user.dart';
import '../../../photos/domain/repositories/photo_repository.dart';
import '../../domain/entities/feed_item.dart';
import '../../domain/entities/reaction.dart';
import '../../domain/repositories/feed_repository.dart';
import '../datasources/feed_remote_datasource.dart';
import '../datasources/reaction_outbox.dart';
import '../models/feed_row.dart';

@LazySingleton(as: FeedRepository)
class FeedRepositoryImpl implements FeedRepository {
  FeedRepositoryImpl(
    this._remote,
    this._user,
    this._cache,
    this._photos,
    this._outbox,
  ) {
    // Lives as long as the app.
    Reachability.instance.changes.listen((online) {
      if (online) _sendReactions();
    });
  }

  final FeedRemoteDataSource _remote;
  final CurrentUser _user;
  final JsonCache _cache;
  final PhotoRepository _photos;
  final ReactionOutbox _outbox;

  static const _pageKey = 'feed';
  static const _hintKey = 'feed_share_hint';

  /// Bumped by [forgetStored], so an answer asked for before it is not kept.
  int _forgotten = 0;

  /// The stored page is read and written back by two hands: a new page and a
  /// reaction.
  Future<void> _lock = Future.value();

  /// What I chose while each page was being asked for: its answer may be from
  /// before, even if the choice has already been sent.
  final _meanwhile = <Map<String, String?>>{};

  Future<void> _sending = Future.value();

  Future<T> _locked<T>(Future<T> Function() body) {
    final result = _lock.then((_) => body());
    _lock = result.then((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  Future<FeedPage?> stored() async {
    final me = _user.id;
    if (me == null) return null;
    final rows = await _storedRows(me);
    return rows == null
        ? null
        : feedPageFrom(rows, me: me, limit: FeedRepository.pageSize);
  }

  Future<List<Map<String, dynamic>>?> _storedRows(String me) async {
    final raw = await _cache.read(me, _pageKey);
    if (raw is! List) return null;
    return [for (final r in raw) Map<String, dynamic>.from(r as Map)];
  }

  @override
  Future<Either<Failure, FeedPage>> page({
    FeedCursor? after,
    int limit = FeedRepository.pageSize,
  }) async {
    final me = _user.id;
    if (me == null) return const Left(AuthFailure(message: 'Not signed in'));
    _sendReactions();
    final asked = _forgotten;
    final chosen = <String, String?>{};
    _meanwhile.add(chosen);
    try {
      final waiting = await _outbox.read(me);
      final answer = await guardRemote(() => _remote.page(after, limit));
      final rows = await _locked(() async {
        final rows = withMyReactions(answer, {...waiting, ...chosen});
        if (after == null && asked == _forgotten) {
          await _cache.write(
            me,
            _pageKey,
            rows.take(FeedRepository.pageSize).toList(),
          );
        }
        return rows;
      });
      final page = feedPageFrom(rows, me: me, limit: limit);
      // All the links of the page in one call, before its cards ask for them.
      await _photos.prepareSources([
        for (final item in page.items)
          if (item case TaskItem(:final photo?)) photo.path,
      ]);
      return Right(page);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } finally {
      _meanwhile.remove(chosen);
    }
  }

  @override
  Stream<void> news() {
    final me = _user.id;
    return me == null ? const Stream.empty() : _remote.news(me);
  }

  @override
  Future<void> forgetStored() async {
    _forgotten++;
    final me = _user.id;
    if (me != null) await _locked(() => _cache.write(me, _pageKey, null));
  }

  final _reacted =
      StreamController<(ReactionTarget, ReactionKind?)>.broadcast();

  @override
  Stream<(ReactionTarget, ReactionKind?)> get reacted => _reacted.stream;

  @override
  Future<void> react(ReactionTarget target, ReactionKind? kind) async {
    final me = _user.id;
    if (me == null) return;
    _reacted.add((target, kind));
    final choice = {targetKey(target): kind?.name};
    for (final page in _meanwhile) {
      page.addAll(choice);
    }
    await _outbox.put(me, targetKey(target), kind?.name);
    await _locked(() async {
      final rows = await _storedRows(me);
      if (rows == null) return;
      await _cache.write(me, _pageKey, withMyReactions(rows, choice));
    });
    _sendReactions();
  }

  void _sendReactions() {
    final me = _user.id;
    if (me == null) return;
    _sending = _sending.then((_) => _send(me)).catchError((Object e) {
      LoggerService.instance.error(
        'Failed to send reactions',
        data: {'operation': 'feed.react', 'error': '$e'},
      );
    });
  }

  Future<void> _send(String me) async {
    while (me == _user.id) {
      final waiting = (await _outbox.read(me)).entries.firstOrNull;
      if (waiting == null) return;
      final MapEntry(key: target, value: kind) = waiting;
      try {
        await guardRemote(
          () => _remote.react(targetParams(targetFromKey(target)), kind),
        );
      } on NetworkException {
        return;
      } on ServerException catch (e) {
        // `KR002`: the card is gone, or I no longer see it.
        if (e.code != 'KR002') {
          LoggerService.instance.error(
            'A reaction was rejected',
            data: {'operation': 'feed.react', 'error': e.message},
          );
        }
      }
      // Only if it is still the last choice; otherwise the new one goes next.
      await _outbox.remove(me, target, kind);
    }
  }

  @override
  Future<Either<Failure, Reactors>> reactors(ReactionTarget target) async {
    final me = _user.id;
    if (me == null) return const Left(AuthFailure(message: 'Not signed in'));
    try {
      final row = await guardRemote(
        () => _remote.reactors(targetParams(target)),
      );
      return Right(reactorsFrom(row, me: me));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    }
  }

  @override
  Future<bool> shareHintAnswered() async {
    final me = _user.id;
    return me == null || await _cache.read(me, _hintKey) == true;
  }

  @override
  Future<void> answerShareHint() async {
    final me = _user.id;
    if (me != null) await _cache.write(me, _hintKey, true);
  }
}
