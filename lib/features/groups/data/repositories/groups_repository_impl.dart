import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/cache/json_cache.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/guard_remote.dart';
import '../../../../core/session/current_user.dart';
import '../../../goals/domain/entities/goal.dart';
import '../../domain/entities/group.dart';
import '../../domain/entities/group_link.dart';
import '../../domain/group_failures.dart';
import '../../domain/repositories/groups_repository.dart';
import '../datasources/groups_remote_datasource.dart';
import '../models/group_row.dart';

@LazySingleton(as: GroupsRepository)
class GroupsRepositoryImpl implements GroupsRepository {
  GroupsRepositoryImpl(this._remote, this._user, this._cache);

  final GroupsRemoteDataSource _remote;
  final CurrentUser _user;
  final JsonCache _cache;

  final _changes = StreamController<void>.broadcast();

  static const _listKey = 'groups';

  /// The ids of the groups with a stored page.
  static const _keptKey = 'group_pages';
  static String _key(String id) => 'group:$id';

  /// Bumped by [forgetStored], so an answer asked for before it is not kept.
  int _forgotten = 0;

  /// The list of stored pages is read and written back by more than one hand.
  Future<void> _lock = Future.value();

  Future<void> _locked(Future<void> Function() body) {
    final result = _lock.then((_) => body());
    _lock = result.then((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<MyGroups?> storedGroups() async {
    final me = _user.id;
    final raw = me == null ? null : await _cache.read(me, _listKey);
    return raw == null ? null : myGroupsFrom(raw);
  }

  @override
  Future<Either<Failure, MyGroups>> groups() => _ask((me) async {
    final asked = _forgotten;
    final raw = await _remote.call('get_groups');
    final mine = myGroupsFrom(raw);
    await _locked(() async {
      if (asked != _forgotten) return;
      await _cache.write(me, _listKey, raw);
      // A group I am no longer in does not stay on the device.
      final ids = {for (final g in mine.groups) g.id};
      for (final id in await _kept(me)) {
        if (!ids.contains(id)) await _forget(me, id);
      }
    });
    return mine;
  });

  @override
  Future<GroupDetail?> storedGroup(String id) async {
    final me = _user.id;
    if (me == null) return null;
    final raw = await _cache.read(me, _key(id));
    return raw is Map<String, dynamic> ? groupDetailFrom(raw, me: me) : null;
  }

  @override
  Future<Either<Failure, GroupDetail?>> group(String id) => _ask((me) async {
    final asked = _forgotten;
    final raw = await _remote.call('get_group', {'p_group': id});
    if (raw is! Map) {
      await _locked(() => _forget(me, id));
      return null;
    }
    final answer = Map<String, dynamic>.from(raw);
    await _locked(() async {
      if (asked != _forgotten) return;
      await _cache.write(me, _key(id), answer);
      await _cache.write(me, _keptKey, {...await _kept(me), id}.toList());
    });
    return groupDetailFrom(answer, me: me);
  });

  @override
  Future<Either<Failure, String>> create(String name, GoalTone tone) => _change(
    'create_group',
    {'p_name': name, 'p_tone': tone.name},
    (raw) => raw! as String,
  );

  @override
  Future<Either<Failure, Unit>> edit(String id, String name, GoalTone tone) =>
      _do('edit_group', {'p_group': id, 'p_name': name, 'p_tone': tone.name});

  @override
  Future<Either<Failure, Unit>> delete(String id) =>
      _goFrom(id, 'delete_group');

  @override
  Future<Either<Failure, Unit>> leave(String id) => _goFrom(id, 'leave_group');

  @override
  Future<Either<Failure, Unit>> invite(String id, String friendId) =>
      _do('invite_to_group', {'p_group': id, 'p_user': friendId});

  @override
  Future<Either<Failure, Unit>> answerInvite(
    String id, {
    required bool accept,
  }) => _do('answer_group_invite', {'p_group': id, 'p_accept': accept});

  @override
  Future<Either<Failure, GroupLink>> link(String id, {bool renew = false}) =>
      _ask(
        (_) async => groupLinkFrom(
          await _remote.call('share_group', {'p_group': id, 'p_renew': renew}),
        ),
      );

  @override
  Future<Either<Failure, GroupPreview>> preview(String code) async {
    final answer = await _ask(
      (_) => _remote.call('preview_group', {'p_code': code}),
    );
    return answer.flatMap(
      (raw) => raw is Map
          ? Right(groupPreviewFrom(Map<String, dynamic>.from(raw)))
          : const Left(GroupLinkFailure()),
    );
  }

  @override
  Future<Either<Failure, String>> join(String code) =>
      _change('join_group', {'p_code': code}, (raw) => raw! as String);

  @override
  Future<Either<Failure, Unit>> setRole(
    String id,
    String userId,
    GroupRole role,
  ) => _do('set_group_role', {
    'p_group': id,
    'p_user': userId,
    'p_role': role.name,
  });

  @override
  Future<Either<Failure, Unit>> remove(String id, String userId) =>
      _do('remove_from_group', {'p_group': id, 'p_user': userId});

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
      await _cache.write(me, _listKey, null);
    });
    _changes.add(null);
  }

  Future<List<String>> _kept(String me) async {
    final ids = await _cache.read(me, _keptKey);
    return ids is List ? ids.cast<String>() : [];
  }

  Future<void> _forget(String me, String id) async {
    await _cache.write(me, _key(id), null);
    await _cache.write(me, _keptKey, [
      for (final other in await _kept(me))
        if (other != id) other,
    ]);
  }

  Future<Either<Failure, Unit>> _goFrom(String id, String function) async {
    final result = await _ask((me) async {
      await _remote.call(function, {'p_group': id});
      await _locked(() => _forget(me, id));
      return unit;
    });
    if (result.isRight()) _changes.add(null);
    return result;
  }

  Future<Either<Failure, Unit>> _do(
    String function,
    Map<String, Object?> params,
  ) => _change(function, params, (_) => unit);

  Future<Either<Failure, T>> _change<T>(
    String function,
    Map<String, Object?> params,
    T Function(Object? raw) build,
  ) async {
    final result = await _ask(
      (_) async => build(await _remote.call(function, params)),
    );
    if (result.isRight()) _changes.add(null);
    return result;
  }

  Future<Either<Failure, T>> _ask<T>(Future<T> Function(String me) body) async {
    final me = _user.id;
    if (me == null) return const Left(AuthFailure(message: 'Not signed in'));
    try {
      return Right(await guardRemote(() => body(me)));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } on ServerException catch (e) {
      // See `20270102000001_groups.sql`.
      return Left(switch (e.code) {
        'KR003' => const GroupFullFailure(),
        'KR004' => const TooManyGroupsFailure(),
        'KR005' => const GroupLinkFailure(),
        _ => ServerFailure(message: e.message),
      });
    }
  }
}
