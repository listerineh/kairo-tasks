import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/network/reachability.dart';
import '../../../goals/domain/entities/goal.dart';
import '../../domain/entities/group.dart';
import '../../domain/repositories/groups_repository.dart';

/// [offline]: nothing stored and the server can't be reached.
enum GroupsStatus { loading, ready, failure, offline }

class GroupsState extends Equatable {
  const GroupsState({
    this.status = GroupsStatus.loading,
    this.mine = const MyGroups(),
    this.answering = const {},
  });

  final GroupsStatus status;
  final MyGroups mine;

  /// The invitations being answered now.
  final Set<String> answering;

  GroupsState copyWith({
    GroupsStatus? status,
    MyGroups? mine,
    Set<String>? answering,
  }) => GroupsState(
    status: status ?? this.status,
    mine: mine ?? this.mine,
    answering: answering ?? this.answering,
  );

  @override
  List<Object?> get props => [status, mine, answering];
}

/// My groups and invitations, in Amigos.
@injectable
class GroupsCubit extends Cubit<GroupsState> {
  GroupsCubit(this._repository) : super(const GroupsState()) {
    _changes = _repository.changes.listen((_) => unawaited(load()));
    _reconnect = Reachability.instance.changes
        .where((online) => online)
        .listen((_) => unawaited(load()));
  }

  final GroupsRepository _repository;
  late final StreamSubscription<void> _changes;
  late final StreamSubscription<bool> _reconnect;

  /// Only the last answer asked for counts.
  int _asked = 0;

  Future<void> load() async {
    final asked = ++_asked;
    if (state.status != GroupsStatus.ready) {
      final stored = await _repository.storedGroups();
      if (isClosed || asked != _asked) return;
      if (stored != null) {
        emit(state.copyWith(status: GroupsStatus.ready, mine: stored));
      }
    }
    final result = await _repository.groups();
    if (isClosed || asked != _asked) return;
    result.fold((failure) {
      if (state.status == GroupsStatus.ready) return;
      emit(
        state.copyWith(
          status: failure is NetworkFailure
              ? GroupsStatus.offline
              : GroupsStatus.failure,
        ),
      );
    }, (mine) => emit(state.copyWith(status: GroupsStatus.ready, mine: mine)));
  }

  /// What went wrong, or null.
  Future<Failure?> answer(GroupInvite invite, {required bool accept}) async {
    emit(state.copyWith(answering: {...state.answering, invite.id}));
    final result = await _repository.answerInvite(invite.id, accept: accept);
    if (isClosed) return null;
    emit(
      state.copyWith(
        answering: {...state.answering}..remove(invite.id),
        // Gone at once; the list that is on its way brings the rest.
        mine: result.isLeft()
            ? state.mine
            : MyGroups(
                groups: state.mine.groups,
                invites: [
                  for (final i in state.mine.invites)
                    if (i.id != invite.id) i,
                ],
              ),
      ),
    );
    return result.fold((failure) => failure, (_) => null);
  }

  /// The id of the new group, or what went wrong.
  Future<(String?, Failure?)> create(String name, GoalTone tone) async =>
      (await _repository.create(
        name,
        tone,
      )).fold((failure) => (null, failure), (id) => (id, null));

  @override
  Future<void> close() async {
    await _changes.cancel();
    await _reconnect.cancel();
    return super.close();
  }
}
