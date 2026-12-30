import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/app/di/injection.dart';
import 'package:kairotasks/app/theme/app_theme.dart';
import 'package:kairotasks/core/session/current_user.dart';
import 'package:kairotasks/features/tasks/domain/entities/task_entity.dart';
import 'package:kairotasks/features/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:kairotasks/features/tasks/presentation/widgets/task_detail_sheet.dart';
import 'package:kairotasks/generated/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  setUpAll(() => getIt.registerSingleton<CurrentUser>(FakeCurrentUser()));
  tearDownAll(() => getIt.unregister<CurrentUser>());

  testWidgets('status and priority chips follow the app language', (
    tester,
  ) async {
    final bloc = MockTasksBloc();
    when(() => bloc.state).thenReturn(const TasksState());
    await tester.pumpWidget(
      BlocProvider<TasksBloc>.value(
        value: bloc,
        child: MaterialApp(
          theme: AppTheme.golden(Brightness.light),
          locale: const Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: TaskDetailSheet(
              task: TaskEntity(
                id: 't1',
                ownerId: 'me',
                title: 'Comprar el HDMI',
                status: TaskStatus.inProgress,
                priority: TaskPriority.urgent,
                createdAt: DateTime(2026),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('En curso'), findsOneWidget);
    expect(find.text('Urgente'), findsOneWidget);
    expect(find.text('InProgress'), findsNothing);
  });
}
