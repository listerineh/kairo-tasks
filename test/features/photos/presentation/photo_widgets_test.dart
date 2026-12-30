import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/app/di/injection.dart';
import 'package:kairotasks/app/theme/app_theme.dart';
import 'package:kairotasks/core/session/current_user.dart';
import 'package:kairotasks/features/photos/domain/entities/task_photo.dart';
import 'package:kairotasks/features/photos/presentation/cubit/photos_cubit.dart';
import 'package:kairotasks/features/photos/presentation/widgets/photo_viewer.dart';
import 'package:kairotasks/features/photos/presentation/widgets/task_photo_image.dart';
import 'package:kairotasks/features/tasks/domain/entities/task_entity.dart';
import 'package:kairotasks/features/tasks/presentation/widgets/task_detail_sheet.dart';
import 'package:kairotasks/features/tasks/presentation/widgets/task_row.dart';
import 'package:kairotasks/generated/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

class MockPhotosCubit extends MockCubit<PhotosState> implements PhotosCubit {}

void main() {
  final photo = TaskPhoto(
    id: 'p1',
    taskId: 't1',
    ownerId: 'me',
    path: 'me/t1/p1.jpg',
    thumbPath: 'me/t1/p1_thumb.jpg',
    width: 4,
    height: 3,
    takenAt: DateTime(2026, 12, 29),
  );

  TaskEntity task({
    String owner = 'me',
    TaskStatus status = TaskStatus.completed,
  }) => TaskEntity(
    id: 't1',
    ownerId: owner,
    title: 'Clean the kitchen',
    status: status,
    createdAt: DateTime(2026),
  );

  late MockPhotosCubit cubit;

  setUpAll(() {
    registerFallbackValue(photo);
    getIt.registerSingleton<CurrentUser>(FakeCurrentUser());
  });

  tearDownAll(() => getIt.unregister<CurrentUser>());

  setUp(() {
    cubit = MockPhotosCubit();
    when(() => cubit.source(any(), thumb: any(named: 'thumb')))
        .thenAnswer((_) async => null);
  });

  void withPhotos(Map<String, TaskPhoto> photos) =>
      when(() => cubit.state).thenReturn(PhotosState(photos: photos));

  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
    BlocProvider<PhotosCubit>.value(
      value: cubit,
      child: MaterialApp(
        theme: AppTheme.golden(Brightness.light),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );

  group('row thumbnail', () {
    testWidgets('a completed task with a photo shows it', (tester) async {
      withPhotos({'t1': photo});
      await pump(
        tester,
        TaskRow(task: task(), now: DateTime(2026, 12, 29), onToggle: () {}),
      );
      expect(find.byType(TaskPhotoImage), findsOneWidget);
    });

    testWidgets('no photo, no thumbnail', (tester) async {
      withPhotos(const {});
      await pump(
        tester,
        TaskRow(task: task(), now: DateTime(2026, 12, 29), onToggle: () {}),
      );
      expect(find.byType(TaskPhotoImage), findsNothing);
    });

    testWidgets('rows without a photos provider still render', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.golden(Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: TaskRow(
              task: task(),
              now: DateTime(2026, 12, 29),
              onToggle: () {},
            ),
          ),
        ),
      );
      expect(find.text('Clean the kitchen'), findsOneWidget);
    });
  });

  group('detail sheet', () {
    testWidgets('an unfinished task of mine offers "With photo"', (
      tester,
    ) async {
      withPhotos(const {});
      await pump(
        tester,
        TaskDetailSheet(task: task(status: TaskStatus.pending)),
      );
      expect(find.text('With photo'), findsOneWidget);
    });

    testWidgets("a friend's task offers no camera", (tester) async {
      withPhotos(const {});
      await pump(
        tester,
        TaskDetailSheet(
          task: task(owner: 'friend', status: TaskStatus.pending),
        ),
      );
      expect(find.text('With photo'), findsNothing);
    });

    testWidgets('my photo shows with change and remove', (tester) async {
      withPhotos({'t1': photo});
      await pump(tester, TaskDetailSheet(task: task()));
      expect(find.byType(TaskPhotoImage), findsOneWidget);
      expect(find.text('Change photo'), findsOneWidget);
      expect(find.text('Remove photo'), findsOneWidget);
    });

    testWidgets("a friend's photo shows, without change or remove", (
      tester,
    ) async {
      withPhotos({'t1': photo});
      await pump(tester, TaskDetailSheet(task: task(owner: 'friend')));
      expect(find.byType(TaskPhotoImage), findsOneWidget);
      expect(find.text('Change photo'), findsNothing);
      expect(find.text('Remove photo'), findsNothing);
    });

    testWidgets('remove asks first', (tester) async {
      withPhotos({'t1': photo});
      when(() => cubit.remove(any())).thenAnswer((_) async {});
      await pump(tester, TaskDetailSheet(task: task()));

      await tester.ensureVisible(find.text('Remove photo'));
      await tester.tap(find.text('Remove photo'));
      await tester.pumpAndSettle();
      expect(find.text('Remove the photo?'), findsOneWidget);
      verifyNever(() => cubit.remove(any()));

      await tester.tap(find.text('Remove photo').last);
      await tester.pumpAndSettle();
      verify(() => cubit.remove('t1')).called(1);
    });
  });

  testWidgets('the viewer closes with its button', (tester) async {
    withPhotos({'t1': photo});
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showPhotoViewer(context, photo, 'Clean the kitchen'),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(PhotoViewer), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(PhotoViewer), findsNothing);
  });
}
