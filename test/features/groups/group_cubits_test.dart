import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/errors/failures.dart';
import 'package:kairotasks/features/goals/domain/entities/goal.dart';
import 'package:kairotasks/features/groups/domain/entities/group.dart';
import 'package:kairotasks/features/groups/domain/group_failures.dart';
import 'package:kairotasks/features/groups/presentation/cubit/group_cubit.dart';
import 'package:kairotasks/features/groups/presentation/cubit/groups_cubit.dart';
import 'package:kairotasks/features/groups/presentation/cubit/join_group_cubit.dart';

import 'fakes.dart';

void main() {
  const code = '0123456789abcdef0123456789abcdef';
  const invite = GroupInvite(
    id: 'coro',
    name: 'Coro',
    tone: GoalTone.iris,
    people: 7,
    invitedBy: 'Ana',
  );
  const coro = GroupPreview(
    name: 'Coro',
    tone: GoalTone.iris,
    people: 7,
    friends: ['Ana'],
  );

  late FakeGroups repo;
  setUp(() => repo = FakeGroups());

  group('my groups', () {
    late GroupsCubit cubit;
    setUp(() {
      cubit = GroupsCubit(repo);
      addTearDown(cubit.close);
    });

    test('shows the stored ones when there is no connection', () async {
      repo
        ..stored = const MyGroups(groups: [casa])
        ..answer = const Left(NetworkFailure());
      await cubit.load();
      expect(cubit.state.status, GroupsStatus.ready);
      expect(cubit.state.mine.groups, [casa]);
    });

    test('says why there is nothing to show', () async {
      repo.answer = const Left(NetworkFailure());
      await cubit.load();
      expect(cubit.state.status, GroupsStatus.offline);
      repo.answer = const Left(ServerFailure());
      await cubit.load();
      expect(cubit.state.status, GroupsStatus.failure);
    });

    test('reads again after a change', () async {
      await cubit.load();
      repo
        ..answer = const Right(MyGroups(groups: [casa]))
        ..change();
      await pumpEventQueue();
      expect(cubit.state.mine.groups, [casa]);
    });

    test('an answered invitation goes at once, unless it failed', () async {
      repo.answer = const Right(MyGroups(invites: [invite]));
      await cubit.load();
      repo.failure = const GroupFullFailure();
      expect(await cubit.answer(invite, accept: true), isA<GroupFullFailure>());
      expect(cubit.state.mine.invites, [invite]);
      expect(cubit.state.answering, isEmpty);
      repo.failure = null;
      expect(await cubit.answer(invite, accept: false), isNull);
      expect(cubit.state.mine.invites, isEmpty);
    });
  });

  group('a group', () {
    test('that is gone is no longer shown, even if it was stored', () async {
      repo.storedDetail = casaFor(GroupRole.member);
      final cubit = GroupCubit(repo, 'casa');
      addTearDown(cubit.close);
      await cubit.load();
      expect(cubit.state, const GroupState(status: GroupStatus.gone));
    });

    test('stays on screen when a refresh fails', () async {
      repo.detail = Right(casaFor(GroupRole.owner));
      final cubit = GroupCubit(repo, 'casa');
      addTearDown(cubit.close);
      await cubit.load();
      repo.detail = const Left(NetworkFailure());
      await cubit.load();
      expect(cubit.state.detail, isNotNull);
    });
  });

  group('a link', () {
    late JoinGroupCubit cubit;
    setUp(() {
      cubit = JoinGroupCubit(repo);
      addTearDown(cubit.close);
    });

    test('shows the group and waits for the tap', () async {
      repo.previewed = const Right(coro);
      await cubit.look('mira https://listerineh.dev/kairo/g/$code');
      expect(cubit.state.status, JoinGroupStatus.ready);
      expect(repo.calls, ['preview $code']);
      await cubit.join();
      expect(cubit.state.status, JoinGroupStatus.joined);
      expect(cubit.state.groupId, 'casa');
    });

    test('of a group I am in goes straight to it', () async {
      repo.previewed = const Right(
        GroupPreview(
          name: 'Casa',
          tone: GoalTone.sage,
          people: 4,
          friends: [],
          mine: 'casa',
        ),
      );
      await cubit.look(code);
      expect(cubit.state.status, JoinGroupStatus.joined);
      expect(cubit.state.groupId, 'casa');
    });

    test('that is not one asks nothing of the server', () async {
      await cubit.look('hola');
      expect(cubit.state.failure, isA<GroupLinkFailure>());
      expect(repo.calls, isEmpty);
    });

    test('that stops working while I look asks for another', () async {
      repo.previewed = const Right(coro);
      await cubit.look(code);
      repo.failure = const GroupLinkFailure();
      await cubit.join();
      expect(cubit.state.status, JoinGroupStatus.asking);
      repo.failure = const GroupFullFailure();
      await cubit.look(code);
      await cubit.join();
      expect(cubit.state.status, JoinGroupStatus.ready);
      expect(cubit.state.failure, isA<GroupFullFailure>());
    });
  });
}
