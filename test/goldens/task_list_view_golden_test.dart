import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kairotasks/features/tasks/domain/entities/task_entity.dart';
import 'package:kairotasks/features/tasks/domain/task_filter.dart';
import 'package:kairotasks/features/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:kairotasks/features/tasks/presentation/cubit/tasks_view_cubit.dart';
import 'package:kairotasks/features/tasks/presentation/widgets/task_list_view.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/golden.dart';
import '../helpers/mocks.dart';

void main() {
  TaskEntity task(
    String id,
    String title, {
    TaskPriority priority = TaskPriority.medium,
  }) => TaskEntity(
    id: id,
    ownerId: 'me',
    title: title,
    priority: priority,
    createdAt: DateTime(2026),
  );

  final tasks = [
    task('1', 'Learn Greek', priority: TaskPriority.high),
    task('2', 'Fix the bike'),
    task('3', 'Plant basil', priority: TaskPriority.low),
    task('4', 'Read Dune', priority: TaskPriority.urgent),
  ];

  goldenTest(
    'tasks_someday',
    size: const Size(390, 760),
    builder: (context) {
      final bloc = MockTasksBloc();
      when(() => bloc.state)
          .thenReturn(TasksState(status: TasksStatus.loaded, tasks: tasks));
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: BlocProvider<TasksBloc>.value(
          value: bloc,
          child: Scaffold(
            body: SafeArea(
              child: TaskListView(
                view: TasksViewCubit(segment: TasksSegment.someday),
              ),
            ),
          ),
        ),
      );
    },
  );
}
