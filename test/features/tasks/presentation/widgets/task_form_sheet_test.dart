import 'package:dartz/dartz.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/app/theme/app_theme.dart';
import 'package:kairotasks/core/errors/failures.dart';
import 'package:kairotasks/features/social/domain/entities/friend.dart';
import 'package:kairotasks/features/tasks/domain/entities/task_draft.dart';
import 'package:kairotasks/features/tasks/domain/entities/task_entity.dart';
import 'package:kairotasks/features/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:kairotasks/features/tasks/presentation/widgets/task_form_sheet.dart';
import 'package:kairotasks/generated/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  // A Tuesday; "This weekend" is Saturday the 24th.
  final now = DateTime(2026, 10, 20, 15);
  const ana = Friend(id: 'ana', displayName: 'Ana Torres');
  late MockTasksBloc bloc;

  setUpAll(() => registerFallbackValue(const TasksLoadRequested()));

  setUp(() {
    bloc = MockTasksBloc();
    when(() => bloc.state).thenReturn(const TasksState());
  });

  /// Opens the form on a pushed route so saving can pop it.
  Future<void> open(
    WidgetTester tester, {
    TaskEntity? task,
    String? initialFriendId,
    DateTime? initialStart,
    String currentUserId = 'me',
    List<Friend> friends = const [ana],
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.golden(Brightness.light),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // Kairo holds still, so pumpAndSettle can settle.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: BlocProvider<TasksBloc>.value(
          value: bloc,
          child: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => BlocProvider<TasksBloc>.value(
                    value: bloc,
                    child: Scaffold(
                      body: TaskFormSheet(
                        task: task,
                        initialFriendId: initialFriendId,
                        initialStart: initialStart,
                        currentUserId: currentUserId,
                        now: now,
                        loadFriends: () async =>
                            Right<Failure, List<Friend>>(friends),
                      ),
                    ),
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// The bottom save button ("Create task", "Save").
  Finder saveButton() => find.byKey(TaskFormSheet.saveKey);

  TasksEvent lastEvent() =>
      verify(() => bloc.add(captureAny())).captured.last as TasksEvent;

  testWidgets('Return creates the task from the title alone', (tester) async {
    await open(tester);

    await tester.enterText(find.byType(TextField).first, 'Buy milk');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(
      lastEvent(),
      const TaskCreateRequested(title: 'Buy milk', sharedWith: []),
    );
    expect(find.byType(TaskFormSheet), findsNothing);
  });

  group("Don't publish", () {
    final toggle = find.byType(CupertinoSwitch);

    TaskEntity task({String owner = 'me', bool published = true}) => TaskEntity(
      id: 't1',
      ownerId: owner,
      title: 'Doctor',
      published: published,
      createdAt: DateTime(2026),
    );

    testWidgets('is off for a new task and creates it private', (tester) async {
      await open(tester);
      expect(tester.widget<CupertinoSwitch>(toggle).value, isFalse);
      await tester.enterText(find.byType(TextField).first, 'Doctor');
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.tap(saveButton());
      await tester.pumpAndSettle();
      expect((lastEvent() as TaskCreateRequested).published, isFalse);
    });

    testWidgets('an edit sends it only when it changed', (tester) async {
      await open(tester, task: task(published: false));
      expect(tester.widget<CupertinoSwitch>(toggle).value, isTrue);
      await tester.tap(saveButton());
      await tester.pumpAndSettle();
      expect((lastEvent() as TaskEdited).draft.published, isNull);

      await open(tester, task: task(published: false));
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.tap(saveButton());
      await tester.pumpAndSettle();
      expect((lastEvent() as TaskEdited).draft.published, isTrue);
    });

    testWidgets("is not offered on someone else's task", (tester) async {
      await open(tester, task: task(owner: 'ana'));
      expect(toggle, findsNothing);
    });
  });

  testWidgets('Add is disabled until there is a title', (tester) async {
    await open(tester);
    await tester.tap(saveButton());
    await tester.pumpAndSettle();
    verifyNever(() => bloc.add(any()));
    expect(find.byType(TaskFormSheet), findsOneWidget);
  });

  testWidgets('optional sections stay folded until asked for', (tester) async {
    await open(tester);
    expect(find.text('This weekend'), findsNothing);

    await tester.tap(find.text('Date'));
    await tester.pumpAndSettle();
    expect(find.text('This weekend'), findsOneWidget);
    // Opening the date section picks today as a start.
    expect(find.text('Time'), findsOneWidget);
  });

  testWidgets('date chips set a date without a time', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField).first, 'Hike');
    await tester.tap(find.text('Date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('This weekend'));
    await tester.pumpAndSettle();
    await tester.tap(saveButton());
    await tester.pumpAndSettle();

    final event = lastEvent() as TaskCreateRequested;
    expect(event.dueDate, DateTime(2026, 10, 24));
    expect(event.startDate, isNull);
  });

  group('from an empty calendar slot', () {
    testWidgets('pre-fills a 30 minute slot', (tester) async {
      await open(tester, initialStart: DateTime(2026, 10, 22, 9, 15));
      await tester.enterText(find.byType(TextField).first, 'Plan');
      await tester.pump();
      await tester.tap(saveButton());
      await tester.pumpAndSettle();

      final event = lastEvent() as TaskCreateRequested;
      expect(event.startDate, DateTime(2026, 10, 22, 9, 15));
      expect(event.dueDate, DateTime(2026, 10, 22, 9, 45));
    });

    testWidgets('a late slot ends at 23:59, not tomorrow', (tester) async {
      await open(tester, initialStart: DateTime(2026, 10, 22, 23, 45));
      await tester.enterText(find.byType(TextField).first, 'Plan');
      await tester.pump();
      await tester.tap(saveButton());
      await tester.pumpAndSettle();

      final event = lastEvent() as TaskCreateRequested;
      expect(event.dueDate, DateTime(2026, 10, 22, 23, 59));
    });
  });

  testWidgets('editing can remove a date and keeps the rest', (tester) async {
    await open(
      tester,
      task: TaskEntity(
        id: 't1',
        ownerId: 'me',
        title: 'Pay rent',
        priority: TaskPriority.high,
        dueDate: DateTime(2026, 10, 21, 9),
        createdAt: DateTime(2026),
      ),
    );
    expect(find.text('Edit Task'), findsOneWidget);
    expect(find.text('Tomorrow'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Remove date'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Remove date'));
    await tester.pumpAndSettle();
    await tester.tap(saveButton());
    await tester.pumpAndSettle();

    expect(
      lastEvent(),
      const TaskEdited(
        't1',
        TaskDraft(
          title: 'Pay rent',
          priority: TaskPriority.high,
          sharedWithIds: [],
        ),
      ),
    );
  });

  testWidgets('shares with picked friends; Social can preselect one', (
    tester,
  ) async {
    await open(tester, initialFriendId: 'ana');
    // Preselected sharing is visible right away.
    expect(find.text('Ana Torres'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Plan trip');
    await tester.pump();
    await tester.tap(saveButton());
    await tester.pumpAndSettle();

    expect((lastEvent() as TaskCreateRequested).sharedWith, ['ana']);
  });

  testWidgets('only the owner can change sharing', (tester) async {
    await open(
      tester,
      currentUserId: 'someone-else',
      task: TaskEntity(
        id: 't1',
        ownerId: 'me',
        title: 'Shared with me',
        createdAt: DateTime(2026),
      ),
    );
    expect(find.text('Share with'), findsNothing);

    await tester.tap(saveButton());
    await tester.pumpAndSettle();
    expect((lastEvent() as TaskEdited).draft.sharedWithIds, isNull);
  });
}
