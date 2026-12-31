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
import '../../domain/repositories/feed_repository.dart';
import '../datasources/feed_remote_datasource.dart';
import '../models/feed_row.dart';

@LazySingleton(as: FeedRepository)
class FeedRepositoryImpl implements FeedRepository {
  FeedRepositoryImpl(this._remote, this._user, this._cache, this._photos);

  final FeedRemoteDataSource _remote;
  final CurrentUser _user;
  final JsonCache _cache;
  final PhotoRepository _photos;

  static const _pageKey = 'feed';
  static const _hintKey = 'feed_share_hint';

  /// Bumped by [forgetStored], so an answer asked for before it is not kept.
  int _forgotten = 0;

  @override
  Future<FeedPage?> stored() async {
    final me = _user.id;
    if (me == null) return null;
    final raw = await _cache.read(me, _pageKey);
    if (raw is! List) return null;
    return feedPageFrom(
      [for (final r in raw) Map<String, dynamic>.from(r as Map)],
      me: me,
      limit: FeedRepository.pageSize,
    );
  }

  @override
  Future<Either<Failure, FeedPage>> page({
    FeedCursor? after,
    int limit = FeedRepository.pageSize,
  }) async {
    final me = _user.id;
    if (me == null) return const Left(AuthFailure(message: 'Not signed in'));
    final asked = _forgotten;
    try {
      final rows = await guardRemote(() => _remote.page(after, limit));
      if (after == null && asked == _forgotten) {
        await _cache.write(
          me,
          _pageKey,
          rows.take(FeedRepository.pageSize).toList(),
        );
      }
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
    if (me != null) await _cache.write(me, _pageKey, null);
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
