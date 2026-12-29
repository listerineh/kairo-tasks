import 'dart:async';
import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../errors/exceptions.dart';
import '../errors/failures.dart';
import '../network/guard_remote.dart';
import '../network/reachability.dart';

/// The last good copy of data that otherwise needs the network (profile,
/// friends, friends' calendar), so screens can show it offline. One JSON
/// value per user and key, in SharedPreferences like the tasks copy.
@lazySingleton
class JsonCache {
  static const _prefix = 'json_cache_v1';

  static String _key(String userId, String key) => '$_prefix.$userId.$key';

  /// The stored value, or null when there is none or it can't be read.
  Future<Object?> read(String userId, String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(userId, key));
    if (raw == null) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }

  Future<void> write(String userId, String key, Object? value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(userId, key), jsonEncode(value));
  }

  /// Forgets everything stored for [userId] (sign out, account deleted).
  Future<void> clear(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final start = '$_prefix.$userId.';
    for (final key in prefs.getKeys().where((k) => k.startsWith(start))) {
      await prefs.remove(key);
    }
  }

  /// Reads [key] for [userId] from the server, keeping a copy, and falls
  /// back to the copy when the server can't be reached.
  ///
  /// [fetch] returns the raw JSON rows; [build] turns rows (fresh or
  /// cached) into the result. While offline a cached copy is returned at
  /// once and a refresh runs in the background, so a screen never waits on
  /// a dead connection when it has something to show.
  Future<Either<Failure, T>> readThrough<T>({
    required String? userId,
    required String key,
    required Future<Object?> Function() fetch,
    required T Function(Object? raw) build,
  }) async {
    if (userId == null) {
      return const Left(AuthFailure(message: 'Not signed in'));
    }
    final cached = await read(userId, key);
    Future<Object?> refresh() async {
      final raw = await guardRemote(fetch);
      await write(userId, key, raw);
      return raw;
    }

    if (cached != null && !Reachability.instance.online) {
      unawaited(refresh().then((_) {}, onError: (Object _) {}));
      return Right(build(cached));
    }
    try {
      return Right(build(await refresh()));
    } on NetworkException catch (e) {
      return cached != null
          ? Right(build(cached))
          : Left(NetworkFailure(message: e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    }
  }
}
