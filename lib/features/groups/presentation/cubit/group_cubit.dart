import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/network/reachability.dart';
import '../../../goals/domain/entities/goal.dart';
import '../../domain/entities/group.dart';
import '../../domain/entities/group_link.dart';
import '../../domain/repositories/groups_repository.dart';

/// [gone]: it is not there for me, whatever the reason.
enum GroupStatus { loading, ready, gone, failure, offline }

class GroupState extends Equatable {
  const GroupState({this.status = GroupStatus.loading, this.detail});

  final GroupStatus status;

  /// Set when [status] is ready.
  final GroupDetail? detail;

  @override
  List<Object?> get props => [status, detail];
}

/// One group and what can be done in it. Every action answers with what
/// went wrong, or null.
class GroupCubit extends Cubit<GroupState> {
  GroupCubit(this._repository, this.id) : super(const GroupState()) {
    _changes = _repository.changes.listen((_) => unawaited(load()));
    _reconnect = Reachability.instance.changes
        .where((online) => online)
        .listen((_) => unawaited(load()));
  }

  final GroupsRepository _repository;
  final String id;
  late final StreamSubscription<void> _changes;
  late final StreamSubscription<bool> _reconnect;

  /// Only the last answer asked for counts.
  int _asked = 0;

  Future<void> load() async {
    final asked = ++_asked;
    if (state.detail == null) {
      final stored = await _repository.storedGroup(id);
      if (isClosed || asked != _asked) return;
      if (stored != null) {
        emit(GroupState(status: GroupStatus.ready, detail: stored));
      }
    }
    final result = await _repository.group(id);
    if (isClosed || asked != _asked) return;
    result.fold(
      (failure) {
        if (state.detail != null) return;
        emit(
          GroupState(
            status: failure is NetworkFailure
                ? GroupStatus.offline
                : GroupStatus.failure,
          ),
        );
      },
      (detail) => emit(
        detail == null
            ? const GroupState(status: GroupStatus.gone)
            : GroupState(status: GroupStatus.ready, detail: detail),
      ),
    );
  }

  Future<Failure?> edit(String name, GoalTone tone) =>
      _done(_repository.edit(id, name, tone));

  Future<Failure?> delete() => _done(_repository.delete(id));

  Future<Failure?> leave() => _done(_repository.leave(id));

  Future<Failure?> invite(String friendId) =>
      _done(_repository.invite(id, friendId));

  Future<Failure?> setRole(String userId, GroupRole role) =>
      _done(_repository.setRole(id, userId, role));

  Future<Failure?> remove(String userId) =>
      _done(_repository.remove(id, userId));

  Future<Either<Failure, GroupLink>> link({bool renew = false}) =>
      _repository.link(id, renew: renew);

  static Future<Failure?> _done(
    Future<Either<Failure, Object?>> action,
  ) async => (await action).fold((failure) => failure, (_) => null);

  @override
  Future<void> close() async {
    await _changes.cancel();
    await _reconnect.cancel();
    return super.close();
  }
}
