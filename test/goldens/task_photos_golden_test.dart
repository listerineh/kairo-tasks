import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/app/di/injection.dart';
import 'package:kairotasks/core/session/current_user.dart';
import 'package:kairotasks/core/widgets/grouped_section.dart';
import 'package:kairotasks/features/photos/domain/entities/task_photo.dart';
import 'package:kairotasks/features/photos/presentation/cubit/photos_cubit.dart';
import 'package:kairotasks/features/tasks/domain/entities/task_entity.dart';
import 'package:kairotasks/features/tasks/presentation/widgets/task_detail_sheet.dart';
import 'package:kairotasks/features/tasks/presentation/widgets/task_row.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/golden.dart';
import '../helpers/mocks.dart';

class _MockPhotosCubit extends MockCubit<PhotosState> implements PhotosCubit {}

void main() {
  final now = DateTime(2026, 12, 29, 18);
  TaskPhoto photo(String taskId) => TaskPhoto(
    id: 'p-$taskId',
    taskId: taskId,
    ownerId: 'me',
    path: 'me/$taskId/p.jpg',
    thumbPath: 'me/$taskId/p_thumb.jpg',
    width: 4,
    height: 3,
    takenAt: now,
  );
  TaskEntity task(String id, String title) => TaskEntity(
    id: id,
    ownerId: 'me',
    title: title,
    status: TaskStatus.completed,
    completedAt: now,
    createdAt: DateTime(2026),
  );

  late _MockPhotosCubit cubit;

  setUpAll(() {
    registerFallbackValue(photo('x'));
    getIt.registerSingleton<CurrentUser>(FakeCurrentUser());
  });

  tearDownAll(() => getIt.unregister<CurrentUser>());

  setUp(() {
    cubit = _MockPhotosCubit();
    // No image in goldens: the quiet placeholder keeps them deterministic.
    when(
      () => cubit.source(any(), thumb: any(named: 'thumb')),
    ).thenAnswer((_) async => null);
    when(() => cubit.state).thenReturn(
      PhotosState(photos: {'kitchen': photo('kitchen'), 'run': photo('run')}),
    );
  });

  Widget still(Widget child) => Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: BlocProvider<PhotosCubit>.value(
        value: cubit,
        child: Scaffold(body: child),
      ),
    ),
  );

  goldenTest(
    'task_photo_rows',
    size: const Size(390, 220),
    builder: (_) => still(
      Padding(
        padding: const EdgeInsets.all(18),
        child: GroupedSection(
          children: [
            for (final t in [
              task('kitchen', 'Clean the kitchen'),
              task('call', 'Call the dentist'),
              task('run', 'Run 5K'),
            ])
              TaskRow(task: t, now: now, onToggle: () {}),
          ],
        ),
      ),
    ),
  );

  goldenTest(
    'task_detail_photo',
    size: const Size(390, 760),
    builder: (_) => still(
      Align(
        alignment: Alignment.bottomCenter,
        child: TaskDetailSheet(task: task('kitchen', 'Clean the kitchen')),
      ),
    ),
  );
}
