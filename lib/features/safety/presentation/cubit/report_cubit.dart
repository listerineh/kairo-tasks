import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/failures.dart';
import '../../domain/entities/report.dart';
import '../../domain/repositories/safety_repository.dart';

enum ReportStatus { editing, sending, sent, failed, tooMany }

class ReportState extends Equatable {
  const ReportState({
    this.reason,
    this.block = false,
    this.status = ReportStatus.editing,
  });

  final ReportReason? reason;

  /// Whether to block the person too.
  final bool block;
  final ReportStatus status;

  bool get canSend => reason != null && status != ReportStatus.sending;

  ReportState copyWith({
    ReportReason? reason,
    bool? block,
    ReportStatus? status,
  }) => ReportState(
    reason: reason ?? this.reason,
    block: block ?? this.block,
    status: status ?? this.status,
  );

  @override
  List<Object?> get props => [reason, block, status];
}

/// One report being written.
class ReportCubit extends Cubit<ReportState> {
  ReportCubit(this._repository, this.target) : super(const ReportState());

  final SafetyRepository _repository;
  final ReportTarget target;

  void pick(ReportReason reason) =>
      emit(state.copyWith(reason: reason, status: ReportStatus.editing));

  void setBlock({required bool value}) => emit(state.copyWith(block: value));

  /// [note] only goes along with "something else".
  Future<void> send(String note) async {
    final reason = state.reason;
    if (reason == null || !state.canSend) return;
    emit(state.copyWith(status: ReportStatus.sending));
    final text = note.trim();
    final result = await _repository.report(
      target,
      reason,
      note: reason == ReportReason.other && text.isNotEmpty ? text : null,
      block: state.block,
    );
    if (isClosed) return;
    emit(
      state.copyWith(
        status: result.fold(
          (failure) => failure is TooManyReportsFailure
              ? ReportStatus.tooMany
              : ReportStatus.failed,
          (_) => ReportStatus.sent,
        ),
      ),
    );
  }
}
