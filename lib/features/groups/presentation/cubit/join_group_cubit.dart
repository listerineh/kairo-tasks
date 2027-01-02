import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/failures.dart';
import '../../domain/entities/group.dart';
import '../../domain/entities/group_link.dart';
import '../../domain/group_failures.dart';
import '../../domain/repositories/groups_repository.dart';

enum JoinGroupStatus {
  /// Waiting for a pasted link.
  asking,
  loading,

  /// Shows which group it is.
  ready,
  joining,

  /// In: [JoinGroupState.groupId] says where.
  joined,
}

class JoinGroupState extends Equatable {
  const JoinGroupState({
    this.status = JoinGroupStatus.asking,
    this.code,
    this.preview,
    this.groupId,
    this.failure,
  });

  final JoinGroupStatus status;
  final String? code;
  final GroupPreview? preview;
  final String? groupId;

  /// What went wrong with the last step.
  final Failure? failure;

  @override
  List<Object?> get props => [status, code, preview, groupId, failure];
}

/// A link, the group behind it, and joining. Nothing happens in the group
/// before [join].
class JoinGroupCubit extends Cubit<JoinGroupState> {
  JoinGroupCubit(this._repository) : super(const JoinGroupState());

  final GroupsRepository _repository;

  /// Finds the group of what was pasted, or of the link that opened the app.
  Future<void> look(String text) async {
    final code = GroupLink.codeIn(text);
    if (code == null) {
      emit(const JoinGroupState(failure: GroupLinkFailure()));
      return;
    }
    emit(JoinGroupState(status: JoinGroupStatus.loading, code: code));
    final result = await _repository.preview(code);
    if (isClosed) return;
    emit(
      result.fold(
        (failure) => JoinGroupState(code: code, failure: failure),
        (preview) => JoinGroupState(
          status: preview.mine == null
              ? JoinGroupStatus.ready
              : JoinGroupStatus.joined,
          code: code,
          preview: preview,
          groupId: preview.mine,
        ),
      ),
    );
  }

  Future<void> join() async {
    final JoinGroupState(:code, :preview, :status) = state;
    if (code == null || status != JoinGroupStatus.ready) return;
    emit(
      JoinGroupState(
        status: JoinGroupStatus.joining,
        code: code,
        preview: preview,
      ),
    );
    final result = await _repository.join(code);
    if (isClosed) return;
    emit(
      result.fold(
        (failure) => JoinGroupState(
          // A link that stopped working meanwhile: ask for another.
          status: failure is GroupLinkFailure
              ? JoinGroupStatus.asking
              : JoinGroupStatus.ready,
          code: code,
          preview: preview,
          failure: failure,
        ),
        (id) => JoinGroupState(
          status: JoinGroupStatus.joined,
          code: code,
          preview: preview,
          groupId: id,
        ),
      ),
    );
  }
}
