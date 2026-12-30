import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kairotasks/features/goals/domain/entities/goal.dart';
import 'package:kairotasks/features/goals/domain/goal_progress.dart';
import 'package:kairotasks/features/goals/presentation/bloc/goals_bloc.dart';
import 'package:kairotasks/features/goals/presentation/pages/goal_page.dart';
import 'package:kairotasks/features/goals/presentation/widgets/goal_card.dart';
import 'package:kairotasks/features/goals/presentation/widgets/goals_row.dart';
import 'package:kairotasks/features/tasks/domain/entities/task_entity.dart';
import 'package:kairotasks/features/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/golden.dart';
import '../helpers/mocks.dart';

class _MockGoalsBloc extends MockBloc<GoalsEvent, GoalsState>
    implements GoalsBloc {}

void main() {
  // Relative to today, so the due labels read the same on any day.
  final today = DateUtils.dateOnly(DateTime.now());
  final move = Goal(
    id: 'move',
    ownerId: 'me',
    title: 'Move flats',
    description: 'Out of the old place by the end of the month.',
    dueDate: today.add(const Duration(days: 5)),
    createdAt: DateTime(2026),
  );
  final greek = Goal(
    id: 'greek',
    ownerId: 'me',
    title: 'Learn Greek basics',
    tone: GoalTone.iris,
    createdAt: DateTime(2026),
  );
  final run = Goal(
    id: 'run',
    ownerId: 'me',
    title: 'Run a 10K',
    tone: GoalTone.clay,
    dueDate: today.subtract(const Duration(days: 2)),
    createdAt: DateTime(2026),
  );

  TaskEntity task(String goal, String title, {bool done = false}) => TaskEntity(
    id: '$goal-$title',
    ownerId: 'me',
    title: title,
    goalId: goal,
    status: done ? TaskStatus.completed : TaskStatus.pending,
    createdAt: DateTime(2026),
  );

  final tasks = [
    task('move', 'Book the van', done: true),
    task('move', 'Pack the books', done: true),
    task('move', 'Pack the kitchen', done: true),
    task('move', 'Change the address'),
    task('move', 'Clean the old flat'),
    task('greek', 'Alphabet', done: true),
    task('greek', 'Numbers'),
    task('run', 'Run 5K', done: true),
    task('run', 'Run 8K', done: true),
    task('run', 'Run 10K'),
  ];

  Widget still(Widget child) => Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: Scaffold(body: child),
    ),
  );

  goldenTest(
    'goal_card',
    size: const Size(390, 330),
    builder: (_) => still(
      Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            GoalCard(
              goal: move,
              progress: progressOf(move, tasks),
              onTap: () {},
            ),
            const SizedBox(height: 12),
            GoalCard(goal: run, progress: progressOf(run, tasks), onTap: () {}),
          ],
        ),
      ),
    ),
  );

  goldenTest(
    'goals_row',
    size: const Size(390, 230),
    builder: (_) => still(
      Padding(
        padding: const EdgeInsets.all(18),
        child: GoalsRow(
          goals: [run, move, greek],
          tasks: tasks,
          onOpen: (_) {},
          onSeeAll: () {},
        ),
      ),
    ),
  );

  goldenTest(
    'goal_page',
    size: const Size(390, 844),
    builder: (_) {
      final goals = _MockGoalsBloc();
      when(() => goals.state).thenReturn(
        GoalsState(status: GoalsStatus.loaded, goals: [move, greek, run]),
      );
      final tasksBloc = MockTasksBloc();
      when(() => tasksBloc.state)
          .thenReturn(TasksState(status: TasksStatus.loaded, tasks: tasks));
      return still(
        MultiBlocProvider(
          providers: [
            BlocProvider<GoalsBloc>.value(value: goals),
            BlocProvider<TasksBloc>.value(value: tasksBloc),
          ],
          child: const GoalPage(goalId: 'move', currentUserId: 'me'),
        ),
      );
    },
  );
}
