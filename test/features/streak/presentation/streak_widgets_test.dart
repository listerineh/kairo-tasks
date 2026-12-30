import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/app/theme/app_theme.dart';
import 'package:kairotasks/features/streak/presentation/pages/streak_page.dart';
import 'package:kairotasks/features/streak/presentation/widgets/streak_celebration.dart';
import 'package:kairotasks/features/streak/presentation/widgets/streak_confetti.dart';
import 'package:kairotasks/features/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:kairotasks/generated/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

void main() {
  final now = DateTime(2026, 12, 30, 18);

  Widget app(Widget home, {bool reduced = true}) => MaterialApp(
    theme: AppTheme.golden(Brightness.light),
    locale: const Locale('es'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
      child: child!,
    ),
    home: home,
  );

  MockTasksBloc bloc(Set<DateTime> days) {
    final b = MockTasksBloc();
    final state = TasksState(status: TasksStatus.loaded, streakDays: days);
    when(() => b.state).thenReturn(state);
    whenListen(b, const Stream<TasksState>.empty(), initialState: state);
    return b;
  }

  testWidgets('the page shows the current and best streak from stored days', (
    tester,
  ) async {
    final days = {
      for (var d = 1; d <= 5; d++) DateTime(2026, 12, d),
      for (var d = 28; d <= 30; d++) DateTime(2026, 12, d),
    };
    await tester.pumpWidget(
      app(
        BlocProvider<TasksBloc>.value(
          value: bloc(days),
          child: StreakPage(now: now, userId: 'me'),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('3'), findsWidgets);
    expect(find.text('Mejor racha · 5 días'), findsOneWidget);
    expect(find.text('Esta semana'), findsOneWidget);
  });

  testWidgets('a tap on an earned day says how many tasks it had', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        BlocProvider<TasksBloc>.value(
          value: bloc({DateTime(2026, 12, 29)}),
          child: StreakPage(now: now, userId: 'me'),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('29'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Día ganado'), findsWidgets);
  });

  testWidgets('the month arrows stop at the first month with an earned day', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        BlocProvider<TasksBloc>.value(
          value: bloc({DateTime(2026, 11, 30), DateTime(2026, 12, 1)}),
          child: StreakPage(now: now, userId: 'me'),
        ),
      ),
    );
    await tester.pump();
    final back = find.bySemanticsLabel('Mes anterior');
    await tester.tap(back);
    await tester.pump();
    expect(find.text('noviembre de 2026'), findsOneWidget);
    await tester.tap(back);
    await tester.pump();
    expect(find.text('noviembre de 2026'), findsOneWidget);
  });

  testWidgets('reduced motion shows the final number with no confetti', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(const StreakCelebration(streak: 15, autoClose: false)),
    );
    await tester.pump();
    expect(find.byType(StreakConfetti), findsNothing);
    expect(find.text('15'), findsWidgets);
    expect(find.text('¡Racha de 15 días!'), findsOneWidget);
  });

  testWidgets('a milestone gets its own line and the next one', (tester) async {
    await tester.pumpWidget(
      app(const StreakCelebration(streak: 7, autoClose: false)),
    );
    await tester.pump();
    expect(find.text('Hito · ¡Una semana entera!'), findsOneWidget);
    expect(find.text('Siguiente hito: 30 días'), findsOneWidget);
  });

  testWidgets('it closes by itself and on tap', (tester) async {
    await tester.pumpWidget(
      app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showStreakCelebration(context, 4),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(StreakCelebration), findsOneWidget);
    await tester.pump(StreakCelebration.stay);
    await tester.pumpAndSettle();
    expect(find.byType(StreakCelebration), findsNothing);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 300));
    await tester.pumpAndSettle();
    expect(find.byType(StreakCelebration), findsNothing);
  });
}
