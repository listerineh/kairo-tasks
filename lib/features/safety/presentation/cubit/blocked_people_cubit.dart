import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/errors/failures.dart';
import '../../../social/domain/entities/person.dart';
import '../../domain/repositories/safety_repository.dart';

enum BlockedPeopleStatus { loading, ready, failure, offline }

class BlockedPeopleState extends Equatable {
  const BlockedPeopleState({
    this.status = BlockedPeopleStatus.loading,
    this.people = const [],
    this.busyId,
    this.failures = 0,
  });

  final BlockedPeopleStatus status;
  final List<Person> people;

  /// Who is being unblocked now.
  final String? busyId;

  /// Bumped when unblocking fails, so each failure is told once.
  final int failures;

  @override
  List<Object?> get props => [status, people, busyId, failures];
}

/// Yo › Personas bloqueadas.
@injectable
class BlockedPeopleCubit extends Cubit<BlockedPeopleState> {
  BlockedPeopleCubit(this._repository) : super(const BlockedPeopleState());

  final SafetyRepository _repository;

  Future<void> load() async {
    final result = await _repository.blockedPeople();
    if (isClosed) return;
    emit(
      result.fold(
        (failure) => BlockedPeopleState(
          status: failure is NetworkFailure
              ? BlockedPeopleStatus.offline
              : BlockedPeopleStatus.failure,
        ),
        (people) => BlockedPeopleState(
          status: BlockedPeopleStatus.ready,
          people: people,
        ),
      ),
    );
  }

  Future<void> unblock(Person person) async {
    if (state.busyId != null) return;
    final before = state;
    emit(
      BlockedPeopleState(
        status: before.status,
        people: before.people,
        busyId: person.id,
        failures: before.failures,
      ),
    );
    final result = await _repository.unblock(person.id);
    if (isClosed) return;
    emit(
      BlockedPeopleState(
        status: before.status,
        people: [
          for (final p in before.people)
            if (result.isLeft() || p.id != person.id) p,
        ],
        failures: before.failures + (result.isLeft() ? 1 : 0),
      ),
    );
  }
}
