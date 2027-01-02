import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../../goals/domain/entities/goal.dart';
import '../entities/group.dart';
import '../entities/group_link.dart';
import '../group_failures.dart';

/// My groups. Reading works offline from the last answer; changing anything
/// needs the network.
abstract class GroupsRepository {
  /// Fires after every change made from this device, and when what is stored
  /// was dropped.
  Stream<void> get changes;

  /// The copy on this device; null when there is none.
  Future<MyGroups?> storedGroups();

  Future<Either<Failure, MyGroups>> groups();

  Future<GroupDetail?> storedGroup(String id);

  /// Null when it is not there for me, whatever the reason.
  Future<Either<Failure, GroupDetail?>> group(String id);

  /// The id of the new group.
  Future<Either<Failure, String>> create(String name, GoalTone tone);

  Future<Either<Failure, Unit>> edit(String id, String name, GoalTone tone);

  Future<Either<Failure, Unit>> delete(String id);

  Future<Either<Failure, Unit>> leave(String id);

  Future<Either<Failure, Unit>> invite(String id, String friendId);

  Future<Either<Failure, Unit>> answerInvite(String id, {required bool accept});

  /// The link that works, or a new one; with [renew], always a new one.
  Future<Either<Failure, GroupLink>> link(String id, {bool renew = false});

  /// [GroupLinkFailure] when the code does not work.
  Future<Either<Failure, GroupPreview>> preview(String code);

  /// The id of the group.
  Future<Either<Failure, String>> join(String code);

  /// [GroupRole.owner] hands the group over and leaves me as an admin.
  Future<Either<Failure, Unit>> setRole(
    String id,
    String userId,
    GroupRole role,
  );

  Future<Either<Failure, Unit>> remove(String id, String userId);

  /// Drops what is stored: who I may see has changed.
  Future<void> forgetStored();
}
