import 'dart:async';
import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/cache/json_cache.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/guard_remote.dart';
import '../../../../core/session/current_user.dart';
import '../../../photos/domain/repositories/photo_repository.dart';
import '../../domain/entities/profile.dart';
import '../../domain/repositories/profile_repository.dart';

@LazySingleton(as: ProfileRepository)
class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl(
    this._client,
    this._user,
    this._db,
    this._photos,
    this._cache,
  );

  final SupabaseClient _client;
  final CurrentUser _user;

  /// The last profile row seen, shown offline.
  final JsonCache _cache;
  static const _cacheKey = 'profile';

  /// The offline copy of every feature, forgotten when the account is
  /// deleted.
  final AppDatabase _db;

  /// Removes this account's photo files from the device.
  final PhotoRepository _photos;

  // Lives as long as the repository (a singleton).
  final _changes = StreamController<Profile>.broadcast();

  @override
  Stream<Profile> get changes => _changes.stream;

  @override
  Future<Profile?> cachedProfile() async {
    final me = _user.id;
    if (me == null) return null;
    final row = await _cache.read(me, _cacheKey);
    return row is Map ? _profileFrom(Map<String, dynamic>.from(row)) : null;
  }

  @override
  Future<Either<Failure, Profile>> getProfile() => _run((me) async {
    final row = await _client
        .from('profiles')
        .select(
          'id, username, display_name, avatar_url, color, '
          'calendar_visibility, activity_visibility',
        )
        .eq('id', me)
        .single();
    await _cache.write(me, _cacheKey, row);
    return _profileFrom(row);
  });

  @override
  Future<Either<Failure, Profile>> updateProfile(ProfileDraft draft) =>
      _run((me) async {
        final clean = draft.normalized();
        final taken = await _client
            .from('profiles')
            .select('id')
            .eq('username', clean.username)
            .neq('id', me)
            .maybeSingle();
        if (taken != null) throw const UsernameTakenFailure();

        final path = clean.avatarPath;
        final avatarUrl = path == null ? null : await _upload(me, File(path));
        await _client
            .from('profiles')
            .update({
              'display_name': clean.displayName,
              'username': clean.username,
              if (avatarUrl != null) 'avatar_url': avatarUrl,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            })
            .eq('id', me);
        // Auth metadata feeds the first screens before the profile loads.
        await _client.auth.updateUser(
          UserAttributes(
            data: {
              'display_name': clean.displayName,
              'username': clean.username,
              if (avatarUrl != null) 'avatar_url': avatarUrl,
            },
          ),
        );
        final row = await _client
            .from('profiles')
            .select(
              'id, username, display_name, avatar_url, color, '
              'calendar_visibility, activity_visibility',
            )
            .eq('id', me)
            .single();
        await _cache.write(me, _cacheKey, row);
        final profile = _profileFrom(row);
        _changes.add(profile);
        return profile;
      }, timeout: const Duration(seconds: 60));

  @override
  Future<Either<Failure, Unit>> setColor(String color) => _run((me) async {
    await _client
        .from('profiles')
        .update({
          'color': color,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', me);
    await _patchCache(me, {'color': color});
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> setCalendarPublic({required bool value}) =>
      _run((me) async {
        await _client
            .from('profiles')
            .update({
              'calendar_visibility': value ? 'public' : 'private',
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            })
            .eq('id', me);
        await _patchCache(me, {
          'calendar_visibility': value ? 'public' : 'private',
        });
        return unit;
      });

  @override
  Future<Either<Failure, Unit>> setActivityVisibility(
    ActivityVisibility value,
  ) => _run((me) async {
    await _client
        .from('profiles')
        .update({
          'activity_visibility': value.name,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', me);
    await _patchCache(me, {'activity_visibility': value.name});
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> deleteAccount() => _run((me) async {
    // The function finds the user from the session's token, never from an id
    // sent by the app, and removes avatars, rows and the auth user.
    await _client.functions.invoke('delete-account', method: HttpMethod.post);
    // Then nothing of the account stays on this phone: photo files first
    // (their paths live in the tables), then every table.
    await _photos.forgetLocal(me);
    await _db.clearUser(me);
    return unit;
  });

  Future<String> _upload(String me, File file) async {
    final raw = file.path.split('.').last.toLowerCase();
    final ext = const ['jpg', 'jpeg', 'png', 'webp'].contains(raw)
        ? raw
        : 'jpg';
    final type = switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    final name = '$me/avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';
    final bucket = _client.storage.from('avatars');
    await bucket.upload(
      name,
      file,
      fileOptions: FileOptions(contentType: type),
    );
    return bucket.getPublicUrl(name);
  }

  Profile _profileFrom(Map<String, dynamic> row) {
    final auth = _client.auth.currentUser;
    return Profile(
      id: row['id'] as String,
      displayName: (row['display_name'] as String?) ?? '',
      username: (row['username'] as String?) ?? '',
      email: auth?.email,
      avatarUrl: row['avatar_url'] as String?,
      color: row['color'] as String?,
      calendarPublic: row['calendar_visibility'] == 'public',
      activityVisibility:
          ActivityVisibility.values.asNameMap()[row['activity_visibility']] ??
          ActivityVisibility.counts,
      memberSince: DateTime.tryParse(auth?.createdAt ?? '')?.toLocal(),
    );
  }

  Future<void> _patchCache(String me, Map<String, dynamic> changes) async {
    final row = await _cache.read(me, _cacheKey);
    if (row is! Map) return;
    final patched = Map<String, dynamic>.from({...row, ...changes});
    await _cache.write(me, _cacheKey, patched);
    _changes.add(_profileFrom(patched));
  }

  Future<Either<Failure, T>> _run<T>(
    Future<T> Function(String me) body, {
    Duration timeout = remoteTimeout,
  }) async {
    final me = _user.id;
    if (me == null) return const Left(AuthFailure(message: 'Not signed in'));
    try {
      return Right(await guardRemote(() => body(me), timeout: timeout));
    } on Failure catch (f) {
      return Left(f);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    }
  }
}
