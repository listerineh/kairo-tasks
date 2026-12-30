import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/app/di/injection.dart';
import 'package:kairotasks/app/theme/app_theme.dart';
import 'package:kairotasks/core/session/current_user.dart';
import 'package:kairotasks/features/photos/presentation/cubit/photos_cubit.dart';
import 'package:kairotasks/features/tasks/domain/entities/task_entity.dart';
import 'package:kairotasks/features/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:kairotasks/features/tasks/presentation/widgets/task_quick_actions.dart';
import 'package:kairotasks/generated/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

class MockPhotosCubit extends MockCubit<PhotosState> implements PhotosCubit {}

void main() {
  late MockTasksBloc bloc;
  late MockPhotosCubit photos;

  TaskEntity task({
    TaskStatus status = TaskStatus.pending,
    DateTime? due,
    String owner = 'me',
  }) => TaskEntity(
    id: 't1',
    ownerId: owner,
    title: 'Buy the HDMI switch',
    status: status,
    priority: TaskPriority.medium,
    dueDate: due,
    createdAt: DateTime(2026),
  );

  setUpAll(() => getIt.registerSingleton<CurrentUser>(FakeCurrentUser()));
  tearDownAll(() => getIt.unregister<CurrentUser>());

  Future<void> pump(WidgetTester tester, TaskEntity t) {
    bloc = MockTasksBloc();
    photos = MockPhotosCubit();
    when(() => bloc.state).thenReturn(const TasksState());
    when(() => photos.state).thenReturn(const PhotosState());
    return tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<TasksBloc>.value(value: bloc),
          BlocProvider<PhotosCubit>.value(value: photos),
        ],
        child: MaterialApp(
          theme: AppTheme.golden(Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: TaskQuickActions(task: t)),
        ),
      ),
    );
  }

  testWidgets('an undated task of mine gets all three', (tester) async {
    await pump(tester, task());

    expect(find.text('Complete'), findsOneWidget);
    expect(find.text('With photo'), findsOneWidget);
    expect(find.text('Give it a day'), findsOneWidget);
  });

  testWidgets('a dated task has no "Give it a day"', (tester) async {
    await pump(tester, task(due: DateTime(2027)));

    expect(find.text('Give it a day'), findsNothing);
  });

  testWidgets("a friend's task offers no camera", (tester) async {
    await pump(tester, task(owner: 'friend'));

    expect(find.text('With photo'), findsNothing);
  });

  testWidgets('a done task only reopens', (tester) async {
    await pump(tester, task(status: TaskStatus.completed));

    expect(find.text('Reopen'), findsOneWidget);
    expect(find.text('With photo'), findsNothing);
    expect(find.text('Give it a day'), findsNothing);
  });

  testWidgets('Complete toggles the task and offers undo', (tester) async {
    await pump(tester, task());

    await tester.tap(find.text('Complete'));
    await tester.pump();

    verify(() => bloc.add(const TaskStatusToggled('t1'))).called(1);
    expect(find.text('Undo'), findsOneWidget);
  });
}
