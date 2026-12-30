import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/app/theme/app_theme.dart';
import 'package:kairotasks/features/goals/domain/entities/goal.dart';
import 'package:kairotasks/features/goals/domain/goal_progress.dart';
import 'package:kairotasks/features/goals/presentation/bloc/goals_bloc.dart';
import 'package:kairotasks/features/goals/presentation/pages/goal_page.dart';
import 'package:kairotasks/features/goals/presentation/widgets/goal_beads.dart';
import 'package:kairotasks/features/goals/presentation/widgets/goal_form_sheet.dart';
import 'package:kairotasks/features/goals/presentation/widgets/goals_row.dart';
import 'package:kairotasks/features/tasks/domain/entities/task_entity.dart';
import 'package:kairotasks/features/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:kairotasks/features/tasks/presentation/widgets/task_form_sheet.dart';
import 'package:kairotasks/generated/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

class MockGoalsBloc extends MockBloc<GoalsEvent, GoalsState>
    implements GoalsBloc {}

void main() {
  final now = DateTime(2026, 12, 29, 10);
  late MockTasksBloc tasks;
  late MockGoalsBloc goals;

  final goal = Goal(
    id: 'g',
    ownerId: 'me',
    title: 'Move flats',
    dueDate: DateTime(2027, 1, 15),
    createdAt: DateTime(2026),
  );

  TaskEntity task(String id, {bool done = false, DateTime? due}) => TaskEntity(
    id: id,
    ownerId: 'me',
    title: 'Task $id',
    goalId: 'g',
    dueDate: due,
    status: done ? TaskStatus.completed : TaskStatus.pending,
    createdAt: DateTime(2026),
  );

  setUpAll(() {
    registerFallbackValue(const TasksLoadRequested());
    registerFallbackValue(const GoalsLoadRequested());
  });

  setUp(() {
    tasks = MockTasksBloc();
    goals = MockGoalsBloc();
    when(() => tasks.state).thenReturn(const TasksState());
    when(() => goals.state)
        .thenReturn(GoalsState(status: GoalsStatus.loaded, goals: [goal]));
  });

  Widget app(Widget child) => MaterialApp(
    theme: AppTheme.golden(Brightness.light),
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, c) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: c!,
    ),
    home: MultiBlocProvider(
      providers: [
        BlocProvider<TasksBloc>.value(value: tasks),
        BlocProvider<GoalsBloc>.value(value: goals),
      ],
      child: child,
    ),
  );

  /// Pushes [child] so a save can pop it.
  Future<void> openOnRoute(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MultiBlocProvider(
                  providers: [
                    BlocProvider<TasksBloc>.value(value: tasks),
                    BlocProvider<GoalsBloc>.value(value: goals),
                  ],
                  child: Scaffold(body: child),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  group('GoalBeads', () {
    testWidgets('one bead per task, labelled with the count', (tester) async {
      await tester.pumpWidget(
        app(
          const Scaffold(
            body: GoalBeads(
              progress: GoalProgress(done: 2, total: 5),
              tone: GoalTone.sage,
            ),
          ),
        ),
      );
      expect(find.byType(AnimatedContainer), findsNWidgets(5));
      expect(find.bySemanticsLabel('2 of 5 tasks'), findsOneWidget);
    });

    testWidgets('becomes a bar past the bead limit', (tester) async {
      await tester.pumpWidget(
        app(
          const Scaffold(
            body: GoalBeads(
              progress: GoalProgress(done: 10, total: 40),
              tone: GoalTone.blue,
            ),
          ),
        ),
      );
      expect(find.byType(AnimatedContainer), findsNothing);
      expect(find.byType(FractionallySizedBox), findsOneWidget);
    });
  });

  group('GoalFormSheet', () {
    testWidgets('needs a title, then creates the goal', (tester) async {
      await openOnRoute(tester, GoalFormSheet(now: now));
      await tester.tap(find.byKey(GoalFormSheet.saveKey));
      await tester.pumpAndSettle();
      verifyNever(() => goals.add(any()));

      await tester.enterText(find.byType(TextField).first, 'Learn Greek');
      await tester.tap(find.text('In a week'));
      await tester.pump();
      await tester.tap(find.text('Iris'));
      await tester.pump();
      await tester.tap(find.byKey(GoalFormSheet.saveKey));
      await tester.pumpAndSettle();

      final event =
          verify(() => goals.add(captureAny())).captured.single
              as GoalCreateRequested;
      expect(
        event.draft,
        GoalDraft(
          title: 'Learn Greek',
          dueDate: DateTime(2027, 1, 5),
          tone: GoalTone.iris,
        ),
      );
      expect(find.byType(GoalFormSheet), findsNothing);
    });

    testWidgets('a new date moves the tasks that followed the old one', (
      tester,
    ) async {
      when(() => tasks.state).thenReturn(
        TasksState(
          tasks: [
            task('follows', due: DateTime(2027, 1, 15)),
            task('own', due: DateTime(2027, 1, 3)),
          ],
        ),
      );
      await openOnRoute(tester, GoalFormSheet(goal: goal, now: now));
      await tester.tap(find.text('In a week'));
      await tester.pump();
      await tester.tap(find.byKey(GoalFormSheet.saveKey));
      await tester.pumpAndSettle();

      expect(
        verify(() => goals.add(captureAny())).captured.single,
        isA<GoalEdited>(),
      );
      final moved = verify(() => tasks.add(captureAny())).captured;
      expect(moved, hasLength(1));
      final edit = moved.single as TaskEdited;
      expect(edit.taskId, 'follows');
      expect(edit.draft.dueDate, DateTime(2027, 1, 5));
    });
  });

  group('task form', () {
    testWidgets('joining a goal takes its date', (tester) async {
      await openOnRoute(
        tester,
        TaskFormSheet(currentUserId: 'me', now: now, goals: [goal]),
      );
      await tester.enterText(find.byType(TextField).first, 'Pack books');
      await tester.tap(find.text('Goal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move flats'));
      await tester.pumpAndSettle();
      expect(find.text("Takes the goal's date"), findsOneWidget);

      await tester.tap(find.byKey(TaskFormSheet.saveKey));
      await tester.pumpAndSettle();
      final event =
          verify(() => tasks.add(captureAny())).captured.last
              as TaskCreateRequested;
      expect(event.goalId, 'g');
      expect(event.dueDate, DateTime(2027, 1, 15));
    });

    testWidgets('opened from a goal starts in it', (tester) async {
      await openOnRoute(
        tester,
        TaskFormSheet(
          currentUserId: 'me',
          now: now,
          goals: [goal],
          initialGoalId: 'g',
        ),
      );
      await tester.enterText(find.byType(TextField).first, 'Call movers');
      await tester.pump();
      await tester.tap(find.byKey(TaskFormSheet.saveKey));
      await tester.pumpAndSettle();
      final event =
          verify(() => tasks.add(captureAny())).captured.last
              as TaskCreateRequested;
      expect(event.goalId, 'g');
      expect(event.dueDate, DateTime(2027, 1, 15));
    });

    testWidgets('no Goal button without goals', (tester) async {
      await openOnRoute(tester, TaskFormSheet(currentUserId: 'me', now: now));
      expect(find.text('Goal'), findsNothing);
    });
  });

  group('GoalPage', () {
    testWidgets('shows progress, pending tasks and folds the done ones', (
      tester,
    ) async {
      when(() => tasks.state).thenReturn(
        TasksState(
          tasks: [task('a'), task('b', done: true), task('c', done: true)],
        ),
      );
      await tester.pumpWidget(
        app(const GoalPage(goalId: 'g', currentUserId: 'me')),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 of 3 tasks'), findsOneWidget);
      expect(find.text('Task a'), findsOneWidget);
      expect(find.text('Task b'), findsNothing);

      await tester.tap(find.text('Done · 2'));
      await tester.pumpAndSettle();
      expect(find.text('Task b'), findsOneWidget);
    });

    testWidgets('delete asks first', (tester) async {
      await tester.pumpWidget(
        app(const GoalPage(goalId: 'g', currentUserId: 'me')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('More options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete goal'));
      await tester.pumpAndSettle();
      verifyNever(() => goals.add(any()));

      await tester.tap(find.text('Delete goal').last);
      await tester.pumpAndSettle();
      expect(
        verify(() => goals.add(captureAny())).captured.single,
        const GoalDeleted('g'),
      );
    });

    testWidgets('a removed goal says so', (tester) async {
      when(() => goals.state)
          .thenReturn(const GoalsState(status: GoalsStatus.loaded));
      await tester.pumpWidget(
        app(const GoalPage(goalId: 'g', currentUserId: 'me')),
      );
      await tester.pumpAndSettle();
      expect(find.text('This goal no longer exists.'), findsOneWidget);
    });
  });

  group('Hoy', () {
    testWidgets('goalsForToday is empty without a GoalsBloc', (tester) async {
      late List<Goal> found;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              found = goalsForToday(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(found, isEmpty);
    });

    testWidgets('the row lists goals and opens them', (tester) async {
      Goal? opened;
      await tester.pumpWidget(
        app(
          Scaffold(
            body: GoalsRow(
              goals: [goal],
              tasks: [task('a', done: true), task('b')],
              onOpen: (g) => opened = g,
              onSeeAll: () {},
            ),
          ),
        ),
      );
      expect(find.text('Goals'), findsOneWidget);
      expect(find.text('1 of 2'), findsOneWidget);
      await tester.tap(find.text('Move flats'));
      expect(opened, goal);
    });
  });
}
