import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/features/goals/domain/entities/goal.dart';
import 'package:kairotasks/features/goals/domain/repositories/goal_repository.dart';
import 'package:kairotasks/features/goals/presentation/bloc/goals_bloc.dart';
import 'package:kairotasks/features/tasks/domain/entities/task_entity.dart';
import 'package:mocktail/mocktail.dart';

class MockGoalRepository extends Mock implements GoalRepository {}

void main() {
  late MockGoalRepository repository;
  late StreamController<List<Goal>> goals;
  final now = DateTime(2026, 12, 29, 10);

  final goal = Goal(
    id: 'g',
    ownerId: 'me',
    title: 'Mudarme',
    createdAt: DateTime(2026),
  );

  TaskEntity task(String id, {bool done = false}) => TaskEntity(
    id: id,
    ownerId: 'me',
    title: id,
    goalId: 'g',
    status: done ? TaskStatus.completed : TaskStatus.pending,
    createdAt: DateTime(2026),
  );

  setUpAll(() => registerFallbackValue(const GoalDraft(title: 'x')));

  setUp(() {
    repository = MockGoalRepository();
    goals = StreamController<List<Goal>>();
    when(() => repository.watchGoals()).thenAnswer((_) => goals.stream);
    when(() => repository.setCompletedAt(any(), any()))
        .thenAnswer((_) async => const Right(unit));
    when(() => repository.createGoal(any()))
        .thenAnswer((_) async => Right(goal));
  });

  tearDown(() => unawaited(goals.close()));

  GoalsBloc build() => GoalsBloc(repository, clock: () => now);

  blocTest<GoalsBloc, GoalsState>(
    'loads goals from the repository',
    build: build,
    act: (bloc) async {
      bloc.add(const GoalsLoadRequested());
      await pumpEventQueue();
      goals.add([goal]);
    },
    expect: () => [
      const GoalsState(status: GoalsStatus.loading),
      GoalsState(status: GoalsStatus.loaded, goals: [goal]),
    ],
  );

  blocTest<GoalsBloc, GoalsState>(
    'completing the last task celebrates once and stores completedAt',
    build: build,
    act: (bloc) async {
      bloc.add(const GoalsLoadRequested());
      await pumpEventQueue();
      goals.add([goal]);
      await pumpEventQueue();
      bloc.add(GoalsTasksChanged([task('a', done: true), task('b')]));
      await pumpEventQueue();
      bloc.add(
        GoalsTasksChanged([task('a', done: true), task('b', done: true)]),
      );
      await pumpEventQueue();
      // A later snapshot with the same state doesn't celebrate again.
      bloc
        ..add(const GoalAchievementSeen())
        ..add(
          GoalsTasksChanged([task('a', done: true), task('b', done: true)]),
        );
    },
    skip: 2,
    expect: () => [
      GoalsState(status: GoalsStatus.loaded, goals: [goal], achieved: goal),
      GoalsState(status: GoalsStatus.loaded, goals: [goal]),
    ],
    verify: (_) => verify(() => repository.setCompletedAt('g', now)).called(1),
  );

  blocTest<GoalsBloc, GoalsState>(
    'a goal already complete when first seen is not celebrated',
    build: build,
    act: (bloc) async {
      bloc.add(const GoalsLoadRequested());
      await pumpEventQueue();
      goals.add([goal]);
      await pumpEventQueue();
      bloc.add(GoalsTasksChanged([task('a', done: true)]));
    },
    skip: 2,
    expect: () => <GoalsState>[],
  );

  blocTest<GoalsBloc, GoalsState>(
    'goals loaded before tasks keep their completedAt',
    build: build,
    act: (bloc) async {
      bloc.add(const GoalsLoadRequested());
      await pumpEventQueue();
      goals.add([
        Goal(
          id: 'g',
          ownerId: 'me',
          title: 'Done',
          createdAt: DateTime(2026),
          completedAt: DateTime(2026, 12),
        ),
      ]);
    },
    verify: (_) => verifyNever(() => repository.setCompletedAt(any(), any())),
  );

  blocTest<GoalsBloc, GoalsState>(
    'create remembers the new goal',
    build: build,
    act: (bloc) =>
        bloc.add(const GoalCreateRequested(GoalDraft(title: 'Mudarme'))),
    expect: () => [const GoalsState(lastCreatedId: 'g')],
  );
}
