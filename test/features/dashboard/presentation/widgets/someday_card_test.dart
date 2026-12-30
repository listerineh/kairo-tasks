import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/app/theme/app_theme.dart';
import 'package:kairotasks/features/dashboard/presentation/widgets/someday_card.dart';
import 'package:kairotasks/features/tasks/domain/entities/task_entity.dart';
import 'package:kairotasks/features/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:kairotasks/generated/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockTasksBloc bloc;

  final task = TaskEntity(
    id: 's1',
    ownerId: 'me',
    title: 'Learn to juggle',
    status: TaskStatus.pending,
    priority: TaskPriority.medium,
    createdAt: DateTime(2026),
  );

  Future<void> pump(WidgetTester tester) {
    bloc = MockTasksBloc();
    when(() => bloc.state).thenReturn(const TasksState());
    return tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.golden(Brightness.light),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider<TasksBloc>.value(
          value: bloc,
          child: Scaffold(
            body: SingleChildScrollView(
              child: SomedayCard(count: 1, tasks: [task], onSeeAll: () {}),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('a full swipe right completes the task, no photo needed', (
    tester,
  ) async {
    await pump(tester);

    await tester.drag(find.text('Learn to juggle'), const Offset(600, 0));
    await tester.pumpAndSettle();

    verify(() => bloc.add(const TaskStatusToggled('s1'))).called(1);
    expect(find.text('Undo'), findsOneWidget);
  });

  testWidgets('a swipe left offers edit and delete only', (tester) async {
    await pump(tester);

    await tester.drag(find.text('Learn to juggle'), const Offset(-300, 0));
    await tester.pumpAndSettle();

    expect(find.text('Delete'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Give it a day'), findsNothing);
  });
}
