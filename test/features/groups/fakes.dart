import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:kairotasks/core/errors/failures.dart';
import 'package:kairotasks/features/goals/domain/entities/goal.dart';
import 'package:kairotasks/features/groups/domain/entities/group.dart';
import 'package:kairotasks/features/groups/domain/entities/group_link.dart';
import 'package:kairotasks/features/groups/domain/repositories/groups_repository.dart';

const casa = Group(
  id: 'casa',
  name: 'Casa',
  tone: GoalTone.sage,
  role: GroupRole.owner,
  people: 4,
);

/// Casa as seen by someone with [role]. Ana is a friend; Luis and Marta are
/// not.
GroupDetail casaFor(GroupRole role) => GroupDetail(
  group: Group(
    id: casa.id,
    name: casa.name,
    tone: casa.tone,
    role: role,
    people: 4,
  ),
  members: [
    GroupMember(id: 'me', role: role, displayName: 'Sofía', isMe: true),
    GroupMember(
      id: 'ana',
      role: role == GroupRole.owner ? GroupRole.admin : GroupRole.owner,
      displayName: 'Ana Ruiz',
      username: 'ana',
      color: '#C26A3D',
      isFriend: true,
    ),
    const GroupMember(
      id: 'luis',
      role: GroupRole.member,
      displayName: 'Luis Vega',
      username: 'luis',
      color: '#3F6FA8',
    ),
    const GroupMember(
      id: 'marta',
      role: GroupRole.member,
      displayName: 'Marta Gil',
      username: 'marta',
      color: '#A1842A',
    ),
  ],
  invited: role.canManage ? const {'ivan'} : const {},
  heir: role == GroupRole.owner ? 'ana' : null,
);

/// Answers with what it holds and writes down what it is asked.
class FakeGroups implements GroupsRepository {
  MyGroups? stored;
  Either<Failure, MyGroups> answer = const Right(MyGroups());
  GroupDetail? storedDetail;
  Either<Failure, GroupDetail?> detail = const Right(null);
  Either<Failure, GroupPreview> previewed = const Left(NetworkFailure());

  /// Fails every change with this.
  Failure? failure;
  final calls = <String>[];
  final _changes = StreamController<void>.broadcast(sync: true);

  void change() => _changes.add(null);

  Future<Either<Failure, T>> _do<T>(String call, T value) async {
    calls.add(call);
    if (failure case final f?) return Left(f);
    return Right(value);
  }

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<MyGroups?> storedGroups() async => stored;

  @override
  Future<Either<Failure, MyGroups>> groups() async => answer;

  @override
  Future<GroupDetail?> storedGroup(String id) async => storedDetail;

  @override
  Future<Either<Failure, GroupDetail?>> group(String id) async => detail;

  @override
  Future<Either<Failure, String>> create(String name, GoalTone tone) =>
      _do('create $name ${tone.name}', 'new');

  @override
  Future<Either<Failure, Unit>> edit(String id, String name, GoalTone tone) =>
      _do('edit $id $name ${tone.name}', unit);

  @override
  Future<Either<Failure, Unit>> delete(String id) => _do('delete $id', unit);

  @override
  Future<Either<Failure, Unit>> leave(String id) => _do('leave $id', unit);

  @override
  Future<Either<Failure, Unit>> invite(String id, String friendId) =>
      _do('invite $id $friendId', unit);

  @override
  Future<Either<Failure, Unit>> answerInvite(
    String id, {
    required bool accept,
  }) => _do('answer $id $accept', unit);

  @override
  Future<Either<Failure, GroupLink>> link(String id, {bool renew = false}) =>
      _do(
        'link $id $renew',
        GroupLink(code: 'a' * 32, expiresAt: DateTime(2027, 1, 8)),
      );

  @override
  Future<Either<Failure, GroupPreview>> preview(String code) async {
    calls.add('preview $code');
    return previewed;
  }

  @override
  Future<Either<Failure, String>> join(String code) =>
      _do('join $code', 'casa');

  @override
  Future<Either<Failure, Unit>> setRole(
    String id,
    String userId,
    GroupRole role,
  ) => _do('role $id $userId ${role.name}', unit);

  @override
  Future<Either<Failure, Unit>> remove(String id, String userId) =>
      _do('remove $id $userId', unit);

  @override
  Future<void> forgetStored() async {}
}
