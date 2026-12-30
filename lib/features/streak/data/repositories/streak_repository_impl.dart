import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/network_info.dart';
import '../../../../core/services/logger_service.dart';
import '../../../../core/session/current_user.dart';
import '../../../tasks/domain/streak.dart';
import '../../domain/repositories/streak_repository.dart';
import '../datasources/streak_local_store.dart';
import '../datasources/streak_remote_datasource.dart';

/// Offline-first earned days: written on the device first, sent to the
/// server when online, merged with the server's days on refresh. Rows are
/// only added, so there are no conflicts to resolve.
@LazySingleton(as: StreakRepository)
class StreakRepositoryImpl implements StreakRepository {
  StreakRepositoryImpl(this._remote, this._local, this._network, this._user);

  final StreakRemoteDataSource _remote;
  final StreakLocalStore _local;
  final NetworkInfo _network;
  final CurrentUser _user;

  static const _signedOut = AuthFailure(message: 'Not signed in');

  final _changed = StreamController<void>.broadcast();
  // Lives as long as the repository (a singleton).
  // ignore: cancel_subscriptions
  StreamSubscription<bool>? _connectivity;
  Future<void> _lock = Future.value();
  Future<void> _syncing = Future.value();

  Future<T> _locked<T>(Future<T> Function() body) {
    final result = _lock.then((_) => body());
    _lock = result.then((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  Stream<Set<DateTime>> watchDays() {
    late final StreamController<Set<DateTime>> out;
    StreamSubscription<void>? changes;

    Future<void> emitStored(String userId) async {
      final days = await _local.readDays(userId);
      if (!out.isClosed) {
        out.add({for (final d in days) Streak.parseDay(d.day)});
      }
    }

    out = StreamController<Set<DateTime>>(
      onListen: () {
        final userId = _user.id;
        if (userId == null) {
          out
            ..add(const {})
            ..close();
          return;
        }
        _connectivity ??= _network.onConnectionChanged.listen((online) {
          if (online) _kickSync();
        }, onError: (Object _) {});
        changes = _changed.stream.listen((_) => unawaited(emitStored(userId)));
        unawaited(() async {
          await emitStored(userId);
          await _refresh(userId);
          _kickSync();
        }());
      },
      onCancel: () async {
        await changes?.cancel();
        unawaited(out.close());
      },
    );
    return out.stream;
  }

  @override
  Future<Either<Failure, bool>> recordDay(DateTime at) async {
    final userId = _user.id;
    if (userId == null) return const Left(_signedOut);
    final added = await _locked(
      () => _local.addDays(userId, [
        StoredStreakDay(Streak.dayKey(at), at.toUtc().toIso8601String()),
      ]),
    );
    if (added > 0) {
      _changed.add(null);
      _kickSync();
    }
    return Right(added > 0);
  }

  @override
  Future<void> backfill(Iterable<DateTime> days) async {
    final userId = _user.id;
    if (userId == null) return;
    final added = await _locked(() async {
      if (await _local.backfilled(userId)) return 0;
      final n = await _local.addDays(userId, [
        for (final d in days)
          StoredStreakDay(
            Streak.dayKey(d),
            // The day's local noon: the time of day is not known any more.
            DateTime(d.year, d.month, d.day, 12).toUtc().toIso8601String(),
          ),
      ]);
      await _local.setBackfilled(userId);
      return n;
    });
    if (added > 0) {
      _changed.add(null);
      _kickSync();
    }
  }

  /// Adds the server's days this device does not have (another device, a
  /// reinstall).
  Future<void> _refresh(String userId) async {
    try {
      final rows = await _remote.fetchDays();
      final added = await _locked(
        () => _local.addDays(userId, [
          for (final r in rows)
            StoredStreakDay(
              r['day'] as String,
              r['earned_at'] as String,
              synced: true,
            ),
        ]),
      );
      if (added > 0) _changed.add(null);
    } on NetworkException {
      // Offline: the device copy stands.
    } on ServerException catch (e) {
      _log('streak.refresh', e.message);
    }
  }

  void _kickSync() {
    final userId = _user.id;
    if (userId == null) return;
    _syncing = _syncing.then((_) => _sync(userId)).catchError((Object e) {
      _log('streak.sync', '$e');
    });
  }

  Future<void> _sync(String userId) async {
    final waiting = [
      for (final d in await _local.readDays(userId))
        if (!d.synced) d,
    ];
    if (waiting.isEmpty) return;
    try {
      await _remote.insertDays([
        for (final d in waiting)
          {'user_id': userId, 'day': d.day, 'earned_at': d.earnedAt},
      ]);
      await _locked(
        () => _local.markSynced(userId, [for (final d in waiting) d.day]),
      );
    } on NetworkException {
      // Sent when the connection comes back.
    } on ServerException catch (e) {
      _log('streak.sync.rejected', e.message);
    }
  }

  /// Waits for the days being sent (tests).
  Future<void> get settled => _syncing;

  static void _log(String operation, String detail) => LoggerService.instance
      .warning('Streak sync', data: {'operation': operation, 'detail': detail});
}
