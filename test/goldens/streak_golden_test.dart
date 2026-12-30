import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kairotasks/features/streak/presentation/pages/streak_page.dart';
import 'package:kairotasks/features/streak/presentation/widgets/streak_celebration.dart';
import 'package:kairotasks/features/streak/presentation/widgets/streak_lost.dart';
import 'package:kairotasks/features/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/golden.dart';
import '../helpers/mocks.dart';

void main() {
  final now = DateTime(2026, 12, 30, 18);
  final earned = {
    for (final d in [1, 2, 3, 4, 5, 8, 9, 10, 13]) DateTime(2026, 12, d),
    for (var d = 16; d <= 30; d++) DateTime(2026, 12, d),
  };

  Widget still(Widget child) => Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: child,
    ),
  );

  Widget page(Set<DateTime> days) {
    final bloc = MockTasksBloc();
    final state = TasksState(status: TasksStatus.loaded, streakDays: days);
    when(() => bloc.state).thenReturn(state);
    whenListen(bloc, const Stream<TasksState>.empty(), initialState: state);
    return still(
      BlocProvider<TasksBloc>.value(
        value: bloc,
        child: StreakPage(now: now, userId: 'me'),
      ),
    );
  }

  goldenTest(
    'streak_page',
    size: const Size(390, 844),
    builder: (_) => page(earned),
  );

  goldenTest(
    'streak_page_empty',
    size: const Size(390, 844),
    builder: (_) => page(const {}),
  );

  // Lost: the last earned day was the 27th, so today starts at 0 and only
  // the best streak remains.
  goldenTest(
    'streak_page_lost',
    size: const Size(390, 844),
    builder: (_) =>
        page({for (var d = 19; d <= 27; d++) DateTime(2026, 12, d)}),
  );

  goldenTest(
    'streak_celebration',
    size: const Size(390, 844),
    builder: (_) => still(
      StreakCelebration(streak: 15, autoClose: false, onOpenStreak: () {}),
    ),
  );

  goldenTest(
    'streak_milestone',
    size: const Size(390, 844),
    builder: (_) => still(
      StreakCelebration(streak: 30, autoClose: false, onOpenStreak: () {}),
    ),
  );

  goldenTest(
    'streak_lost',
    size: const Size(390, 844),
    builder: (_) => still(const StreakLost(lost: 9)),
  );
}
