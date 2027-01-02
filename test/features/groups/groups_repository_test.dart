import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/cache/json_cache.dart';
import 'package:kairotasks/core/errors/exceptions.dart';
import 'package:kairotasks/core/errors/failures.dart';
import 'package:kairotasks/features/goals/domain/entities/goal.dart';
import 'package:kairotasks/features/groups/data/datasources/groups_remote_datasource.dart';
import 'package:kairotasks/features/groups/data/repositories/groups_repository_impl.dart';
import 'package:kairotasks/features/groups/domain/entities/group.dart';
import 'package:kairotasks/features/groups/domain/group_failures.dart';

import '../../helpers/mocks.dart';
import '../../helpers/test_database.dart';

class _FakeRemote implements GroupsRemoteDataSource {
  Exception? error;
  final answers = <String, Object?>{};
  final calls = <List<Object?>>[];

  @override
  Future<Object?> call(
    String function, [
    Map<String, Object?> params = const {},
  ]) async {
    if (error case final e?) throw e;
    calls.add([function, params]);
    return answers[function];
  }
}

void main() {
  late _FakeRemote remote;
  late GroupsRepositoryImpl repo;
  late String me;
  late int changes;

  const offline = NetworkException(message: 'offline');

  Map<String, dynamic> row(String id) => {
    'id': id,
    'name': 'Casa',
    'tone': 'clay',
    'role': 'admin',
    'people': 2,
  };

  setUp(() {
    final db = testDatabase();
    addTearDown(db.close);
    final user = FakeCurrentUser();
    me = user.id!;
    remote = _FakeRemote();
    remote.answers['get_groups'] = {
      'groups': [row('g1')],
      'invites': [
        {
          'id': 'g2',
          'name': 'Coro',
          'tone': 'neon',
          'people': 7,
          'invited_by': 'Ana',
        },
      ],
    };
    remote.answers['get_group'] = {
      ...row('g1'),
      'members': [
        {'id': 'ana', 'role': 'owner', 'username': 'ana', 'friend': true},
        {'id': me, 'role': 'admin', 'username': 'yo', 'friend': false},
        {'id': 'leo', 'role': 'member', 'blocked': true},
      ],
      'invited': ['luis'],
    };
    repo = GroupsRepositoryImpl(remote, user, JsonCache(db));
    changes = 0;
    final sub = repo.changes.listen((_) => changes++);
    addTearDown(sub.cancel);
  });

  T value<T>(Either<Failure, T> result) =>
      result.fold((f) => throw StateError('$f'), (v) => v);
  Failure? failure<T>(Either<Failure, T> result) =>
      result.fold((f) => f, (_) => null);

  test(
    'reads my groups and invitations, also later without a connection',
    () async {
      expect(await repo.storedGroups(), isNull);
      final mine = value(await repo.groups());
      expect(mine.groups.single.tone, GoalTone.clay);
      expect(mine.groups.single.role, GroupRole.admin);
      expect(mine.invites.single.invitedBy, 'Ana');
      // A tone from a newer server.
      expect(mine.invites.single.tone, GoalTone.sage);

      remote.error = offline;
      expect(failure(await repo.groups()), isA<NetworkFailure>());
      expect(await repo.storedGroups(), mine);
    },
  );

  test('reads the people of a group', () async {
    final detail = value(await repo.group('g1'))!;
    expect(remote.calls.single, [
      'get_group',
      {'p_group': 'g1'},
    ]);
    expect([for (final m in detail.members) m.isMe], [false, true, false]);
    expect(detail.members.first.isFriend, isTrue);
    expect(detail.members.last.blocked, isTrue);
    expect(detail.members.last.name, isEmpty);
    expect(detail.invited, {'luis'});
    expect(await repo.storedGroup('g1'), detail);
  });

  group('a stored group goes away', () {
    setUp(() => repo.group('g1'));

    test('when it is not there for me', () async {
      remote.answers['get_group'] = null;
      expect(value(await repo.group('g1')), isNull);
      expect(await repo.storedGroup('g1'), isNull);
    });

    test('when it is not in my list', () async {
      remote.answers['get_groups'] = {'groups': <Object>[], 'invites': null};
      await repo.groups();
      expect(await repo.storedGroup('g1'), isNull);
    });

    test('after leaving or deleting it', () async {
      await repo.leave('g1');
      expect(await repo.storedGroup('g1'), isNull);
      await repo.group('g1');
      await repo.delete('g1');
      expect(await repo.storedGroup('g1'), isNull);
    });

    test('with everything else, when who I may see changes', () async {
      await repo.groups();
      await repo.forgetStored();
      expect(await repo.storedGroup('g1'), isNull);
      expect(await repo.storedGroups(), isNull);
      await pumpEventQueue();
      expect(changes, 1);
    });

    test('but not when leaving fails', () async {
      remote.error = offline;
      await repo.leave('g1');
      expect(await repo.storedGroup('g1'), isNotNull);
      expect(changes, 0);
    });
  });

  test('a change says so, and carries what the server asks for', () async {
    remote.answers['create_group'] = 'g9';
    expect(value(await repo.create('Casa', GoalTone.iris)), 'g9');
    await repo.setRole('g1', 'leo', GroupRole.owner);
    await repo.answerInvite('g2', accept: false);
    await pumpEventQueue();
    expect(changes, 3);
    expect(remote.calls, [
      [
        'create_group',
        {'p_name': 'Casa', 'p_tone': 'iris'},
      ],
      [
        'set_group_role',
        {'p_group': 'g1', 'p_user': 'leo', 'p_role': 'owner'},
      ],
      [
        'answer_group_invite',
        {'p_group': 'g2', 'p_accept': false},
      ],
    ]);
  });

  test('a link, and the group behind a code', () async {
    remote.answers['share_group'] = {
      'code': 'abc',
      'expires_at': '2027-01-08T10:00:00Z',
    };
    final link = value(await repo.link('g1', renew: true));
    expect(link.expiresAt.toUtc(), DateTime.utc(2027, 1, 8, 10));
    expect(remote.calls.last.last, {'p_group': 'g1', 'p_renew': true});

    remote.answers['preview_group'] = {
      'name': 'Coro',
      'tone': 'iris',
      'people': 7,
      'friends': ['Ana'],
    };
    expect(value(await repo.preview('abc')).friends, ['Ana']);
    remote.answers['preview_group'] = null;
    expect(failure(await repo.preview('abc')), isA<GroupLinkFailure>());
  });

  test('says which limit was reached', () async {
    for (final (code, kind) in [
      ('KR003', isA<GroupFullFailure>()),
      ('KR004', isA<TooManyGroupsFailure>()),
      ('KR005', isA<GroupLinkFailure>()),
      ('42501', isA<ServerFailure>()),
    ]) {
      remote.error = ServerException(message: 'no', code: code);
      expect(failure(await repo.join('abc')), kind, reason: code);
    }
  });
}
