import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/task_filter.dart';

class TasksViewState extends Equatable {
  const TasksViewState({this.segment = TasksSegment.all, this.query = ''});

  final TasksSegment segment;
  final String query;

  @override
  List<Object?> get props => [segment, query];
}

/// What the Todas page is showing: its segment and search text. Scoped to
/// the page; the priority filter stays in `TasksBloc`.
class TasksViewCubit extends Cubit<TasksViewState> {
  TasksViewCubit({TasksSegment segment = TasksSegment.all})
    : super(TasksViewState(segment: segment));

  void showSegment(TasksSegment segment) =>
      emit(TasksViewState(segment: segment, query: state.query));

  void search(String query) =>
      emit(TasksViewState(segment: state.segment, query: query));
}
