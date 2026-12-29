import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/app/theme/app_theme.dart';
import 'package:kairotasks/features/tasks/domain/entities/task_entity.dart';
import 'package:kairotasks/features/tasks/domain/task_filter.dart';
import 'package:kairotasks/features/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:kairotasks/features/tasks/presentation/cubit/tasks_view_cubit.dart';
import 'package:kairotasks/features/tasks/presentation/widgets/task_feedback.dart';
import 'package:kairotasks/features/tasks/presentation/widgets/task_list_view.dart';
import 'package:kairotasks/generated/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockTasksBloc bloc;
  final today = DateTime.now();

  TaskEntity task(
    String id, {
    DateTime? due,
    TaskStatus status = TaskStatus.pending,
    TaskPriority priority = TaskPriority.medium,
  }) => TaskEntity(
    id: id,
    ownerId: 'me',
    title: 'Task $id',
    dueDate: due,
    status: status,
    priority: priority,
    createdAt: DateTime(2026),
  );

  Future<void> pump(
    WidgetTester tester,
    TasksState state, {
    Stream<TasksState>? states,
    TasksSegment segment = TasksSegment.all,
    bool searchOnly = false,
  }) {
    bloc = MockTasksBloc();
    if (states != null) {
      whenListen(bloc, states, initialState: state);
    } else {
      when(() => bloc.state).thenReturn(state);
    }
    return tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.golden(Brightness.light),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider<TasksBloc>.value(
          value: bloc,
          child: Scaffold(
            body: TaskFeedbackListener(
              child: TaskListView(
                view: TasksViewCubit(segment: segment),
                searchOnly: searchOnly,
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('groups tasks under section headers', (tester) async {
    await pump(
      tester,
      TasksState(
        status: TasksStatus.loaded,
        tasks: [
          task('1', due: DateTime(today.year, today.month, today.day, 23)),
          task('2'),
          task('3', due: DateTime(2000)),
        ],
      ),
    );

    expect(find.text('Overdue'), findsOneWidget);
    expect(find.text('Today'), findsWidgets);
    expect(find.text('No date'), findsOneWidget);
    expect(find.text('Task 1'), findsOneWidget);
  });

  testWidgets('completed tasks stay folded until asked', (tester) async {
    await pump(
      tester,
      TasksState(
        status: TasksStatus.loaded,
        tasks: [task('9', status: TaskStatus.completed)],
      ),
    );

    expect(find.text('Completed · 1'), findsOneWidget);
    expect(find.text('Task 9'), findsNothing);

    await tester.tap(find.text('Completed · 1'));
    await tester.pumpAndSettle();
    expect(find.text('Task 9'), findsOneWidget);
  });

  testWidgets('the priority filter hides other tasks', (tester) async {
    await pump(
      tester,
      TasksState(
        status: TasksStatus.loaded,
        filter: TasksFilter.urgent,
        tasks: [
          task('u', priority: TaskPriority.urgent),
          task('l', priority: TaskPriority.low),
        ],
      ),
    );
    expect(find.text('Task u'), findsOneWidget);
    expect(find.text('Task l'), findsNothing);
  });

  testWidgets('empty list invites to create the first task', (tester) async {
    await pump(tester, const TasksState(status: TasksStatus.loaded));
    expect(find.text('All clear'), findsOneWidget);
    expect(find.text('New Task'), findsOneWidget);
  });

  testWidgets('a load error offers to try again', (tester) async {
    await pump(tester, const TasksState(status: TasksStatus.error));
    await tester.tap(find.text('Try again'));
    verify(() => bloc.add(const TasksLoadRequested())).called(1);
  });

  testWidgets('deleting shows an undo snackbar wired to the bloc', (
    tester,
  ) async {
    final a = task('1');
    // Stub the stream before the page subscribes to it.
    await pump(
      tester,
      TasksState(status: TasksStatus.loaded, tasks: [a]),
      states: Stream.value(
        TasksState(status: TasksStatus.loaded, pendingDeletion: a),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750));

    expect(find.text('Task deleted'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    verify(() => bloc.add(const TaskDeleteUndone())).called(1);
  });

  testWidgets('a failed action shows plain language, never the exception', (
    tester,
  ) async {
    final a = task('1');
    await pump(
      tester,
      TasksState(status: TasksStatus.loaded, tasks: [a]),
      states: Stream.value(
        TasksState(
          status: TasksStatus.loaded,
          tasks: [a],
          errorMessage: 'PostgrestException(code: PGRST205)',
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750));

    expect(find.textContaining('PostgrestException'), findsNothing);
    expect(
      find.text(
        "Something went wrong and your change wasn't saved. Please try again.",
      ),
      findsOneWidget,
    );
  });

  group('segments and search', () {
    TasksState loaded() => TasksState(
      status: TasksStatus.loaded,
      tasks: [
        task('dated', due: DateTime(today.year, today.month, today.day, 23)),
        task('someday'),
        task('done', status: TaskStatus.completed),
      ],
    );

    testWidgets('opens on the segment from the link', (tester) async {
      await pump(tester, loaded(), segment: TasksSegment.someday);
      expect(find.text('Task someday'), findsOneWidget);
      expect(find.text('Task dated'), findsNothing);
    });

    testWidgets('switching segments filters the list', (tester) async {
      await pump(tester, loaded());
      await tester.tap(find.text('Dated'));
      await tester.pumpAndSettle();
      expect(find.text('Task dated'), findsOneWidget);
      expect(find.text('Task someday'), findsNothing);

      await tester.tap(find.text('Done').first);
      await tester.pumpAndSettle();
      // Under Done the completed tasks show without the fold.
      expect(find.text('Task done'), findsOneWidget);
    });

    testWidgets('search narrows and says when nothing matches', (tester) async {
      await pump(tester, loaded());
      await tester.enterText(find.byType(CupertinoSearchTextField), 'some');
      await tester.pumpAndSettle();
      expect(find.text('Task someday'), findsOneWidget);
      expect(find.text('Task dated'), findsNothing);

      await tester.enterText(find.byType(CupertinoSearchTextField), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('No results for “zzz”'), findsOneWidget);
    });
  });

  group('Buscar', () {
    final tasks = TasksState(
      status: TasksStatus.loaded,
      tasks: [
        task('1', due: DateTime(2000)),
        TaskEntity(
          id: 'c',
          ownerId: 'me',
          title: 'Llamar a la cafetería',
          createdAt: DateTime(2026),
        ),
      ],
    );

    testWidgets('shows a hint, no list, until there is a query', (
      tester,
    ) async {
      await pump(tester, tasks, searchOnly: true);
      expect(find.text('Search by title or note'), findsOneWidget);
      expect(find.text('Task 1'), findsNothing);
      expect(find.text('All'), findsNothing);
    });

    testWidgets('finds ignoring accents and hides empty groups', (
      tester,
    ) async {
      await pump(tester, tasks, searchOnly: true);
      await tester.enterText(
        find.byType(CupertinoSearchTextField),
        'cafeteria',
      );
      await tester.pumpAndSettle();
      expect(find.text('Llamar a la cafetería'), findsOneWidget);
      expect(find.text('No date'), findsOneWidget);
      expect(find.text('Overdue'), findsNothing);
    });
  });
}
