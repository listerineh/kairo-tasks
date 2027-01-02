import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/features/feed/domain/entities/feed_item.dart';
import 'package:kairotasks/features/feed/domain/entities/person.dart';
import 'package:kairotasks/features/feed/presentation/bloc/person_bloc.dart';
import 'package:kairotasks/features/feed/presentation/cubit/person_photos_cubit.dart';
import 'package:kairotasks/features/feed/presentation/pages/friend_profile_page.dart';
import 'package:kairotasks/features/feed/presentation/pages/person_photos_page.dart';
import 'package:kairotasks/features/photos/domain/entities/task_photo.dart';
import 'package:kairotasks/features/photos/presentation/cubit/photos_cubit.dart';
import 'package:kairotasks/features/social/domain/entities/friend.dart';
import 'package:kairotasks/features/social/presentation/bloc/social_bloc.dart';
import 'package:kairotasks/features/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/golden.dart';
import '../helpers/mocks.dart';

class _MockPersonBloc extends MockBloc<PersonEvent, PersonState>
    implements PersonBloc {}

class _MockSocialBloc extends MockBloc<SocialEvent, SocialState>
    implements SocialBloc {}

class _MockPhotosCubit extends MockCubit<PhotosState> implements PhotosCubit {}

class _MockPersonPhotos extends MockCubit<PersonPhotosState>
    implements PersonPhotosCubit {}

/// The profile of a friend, with each thing they may share.
void main() {
  final now = DateTime(2026, 12, 31, 18);
  final today = DateTime(2026, 12, 31);
  const ana = FeedActor(id: 'ana', displayName: 'Ana Torres');

  TaskItem photo(String id) => TaskItem(
    id: id,
    actor: ana,
    at: now.subtract(const Duration(hours: 3)),
    day: today,
    title: 'Photo $id',
    photo: TaskPhoto(
      id: id,
      taskId: id,
      ownerId: 'ana',
      path: 'ana/$id/p.jpg',
      thumbPath: 'ana/$id/t.jpg',
      width: 1200,
      height: 900,
      takenAt: now,
    ),
  );
  setUpAll(() => registerFallbackValue(photo('').photo));

  SharedActivity shared({int photos = 0, List<TaskItem> last = const []}) =>
      SharedActivity(
        today: today,
        week: [
          for (final (i, n) in [6, 8, 2, 7, 0, 0, 0].indexed)
            WeekDay(DateTime(2026, 12, 28 + i), n),
        ],
        photos: photos,
        lastPhotos: last,
      );
  PersonState ready(
    PersonActivity activity, [
    List<FeedItem> items = const [],
  ]) => PersonState(
    status: PersonStatus.ready,
    person: Person(streak: 12, weekTasks: 23, activity: activity),
    items: items,
  );

  Widget wrap(BuildContext context, PersonState state, Widget child) {
    final bloc = _MockPersonBloc();
    when(() => bloc.state).thenReturn(state);
    final social = _MockSocialBloc();
    when(() => social.state).thenReturn(
      const SocialState(
        status: SocialStatus.ready,
        friends: [
          Friend(
            id: 'ana',
            displayName: 'Ana Torres',
            username: 'ana',
            color: '#C26A3D',
          ),
        ],
      ),
    );
    final photos = _MockPhotosCubit();
    when(() => photos.state).thenReturn(const PhotosState());
    when(() => photos.source(any(), thumb: any(named: 'thumb')))
        .thenAnswer((_) async => null);
    final tasks = MockTasksBloc();
    when(() => tasks.state)
        .thenReturn(const TasksState(status: TasksStatus.loaded));
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: MultiBlocProvider(
        providers: [
          BlocProvider<TasksBloc>.value(value: tasks),
          BlocProvider<SocialBloc>.value(value: social),
          BlocProvider<PersonBloc>.value(value: bloc),
          BlocProvider<PhotosCubit>.value(value: photos),
        ],
        child: child,
      ),
    );
  }

  goldenTest(
    'person_details',
    size: const Size(390, 760),
    builder: (context) => wrap(
      context,
      ready(shared(photos: 18, last: [photo('1'), photo('2'), photo('3')]), [
        photo('1'),
        TaskItem(
          id: 't',
          actor: ana,
          at: DateTime(2026, 12, 30, 9),
          day: DateTime(2026, 12, 30),
          title: 'Water the plants',
          goalTitle: 'A home I like',
        ),
      ]),
      FriendProfileView(id: 'ana', now: now),
    ),
  );

  goldenTest(
    'person_counts',
    size: const Size(390, 560),
    builder: (context) => wrap(
      context,
      ready(shared(), [
        DayItem(id: '1', actor: ana, at: now, day: today, tasks: 7, goals: 0),
        DayItem(
          id: '2',
          actor: ana,
          at: DateTime(2026, 12, 30, 20),
          day: DateTime(2026, 12, 30),
          tasks: 2,
          goals: 1,
        ),
      ]),
      FriendProfileView(id: 'ana', now: now),
    ),
  );

  goldenTest(
    'person_none',
    size: const Size(390, 420),
    builder: (context) => wrap(
      context,
      ready(const TotalsOnly()),
      FriendProfileView(id: 'ana', now: now),
    ),
  );

  goldenTest(
    'person_gone',
    size: const Size(390, 420),
    builder: (context) => wrap(
      context,
      const PersonState(status: PersonStatus.gone),
      FriendProfileView(id: 'ana', now: now),
    ),
  );

  goldenTest(
    'person_photos',
    size: const Size(390, 480),
    builder: (context) {
      final cubit = _MockPersonPhotos();
      when(() => cubit.state).thenReturn(
        PersonPhotosState(photos: [for (var i = 0; i < 7; i++) photo('$i')]),
      );
      return wrap(
        context,
        const PersonState(),
        BlocProvider<PersonPhotosCubit>.value(
          value: cubit,
          child: const PersonPhotosView(id: 'ana', name: 'Ana Torres'),
        ),
      );
    },
  );
}
