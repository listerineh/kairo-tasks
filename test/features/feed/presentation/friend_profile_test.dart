import 'package:bloc_test/bloc_test.dart';
import 'package:dartz/dartz.dart' show Left, Right;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/app/theme/app_theme.dart';
import 'package:kairotasks/core/errors/failures.dart';
import 'package:kairotasks/core/network/reachability.dart';
import 'package:kairotasks/features/feed/domain/entities/feed_item.dart';
import 'package:kairotasks/features/feed/domain/entities/person.dart';
import 'package:kairotasks/features/feed/domain/entities/reaction.dart';
import 'package:kairotasks/features/feed/domain/repositories/feed_repository.dart';
import 'package:kairotasks/features/feed/domain/repositories/person_repository.dart';
import 'package:kairotasks/features/feed/presentation/bloc/feed_bloc.dart'
    show FeedMore;
import 'package:kairotasks/features/feed/presentation/bloc/person_bloc.dart';
import 'package:kairotasks/features/feed/presentation/cubit/person_photos_cubit.dart';
import 'package:kairotasks/features/feed/presentation/pages/friend_profile_page.dart';
import 'package:kairotasks/features/feed/presentation/pages/person_photos_page.dart';
import 'package:kairotasks/features/feed/presentation/widgets/feed_card.dart';
import 'package:kairotasks/features/feed/presentation/widgets/feed_photo.dart';
import 'package:kairotasks/features/photos/domain/entities/task_photo.dart';
import 'package:kairotasks/features/photos/presentation/cubit/photos_cubit.dart';
import 'package:kairotasks/features/social/domain/entities/friend.dart';
import 'package:kairotasks/features/social/presentation/bloc/social_bloc.dart';
import 'package:kairotasks/features/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:kairotasks/generated/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

class _MockPersonBloc extends MockBloc<PersonEvent, PersonState>
    implements PersonBloc {}

class _MockSocialBloc extends MockBloc<SocialEvent, SocialState>
    implements SocialBloc {}

class _MockPhotosCubit extends MockCubit<PhotosState> implements PhotosCubit {}

class _MockRepository extends Mock implements PersonRepository {}

void main() {
  final now = DateTime(2027, 1, 1, 18);
  final today = DateTime(2027);
  const ana = FeedActor(id: 'ana', displayName: 'Ana Torres');

  TaskItem task(String id, {TaskPhoto? photo}) => TaskItem(
    id: id,
    actor: ana,
    at: now.subtract(const Duration(minutes: 12)),
    day: today,
    title: 'Task $id',
    goalTitle: 'A home I like',
    photo: photo,
  );

  TaskItem withPhoto(String id) => task(
    id,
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

  SharedActivity shared({int photos = 0, List<TaskItem> last = const []}) =>
      SharedActivity(
        today: today,
        week: [
          for (final (i, n) in [4, 0, 1, 2, 2, 0, 0].indexed)
            WeekDay(DateTime(2026, 12, 28 + i), n),
        ],
        photos: photos,
        lastPhotos: last,
      );

  Person person(PersonActivity activity) =>
      Person(streak: 12, weekTasks: 9, activity: activity);

  late _MockPersonBloc bloc;
  late _MockSocialBloc social;
  late _MockPhotosCubit photos;

  setUp(() {
    Reachability.instance.reset();
    bloc = _MockPersonBloc();
    social = _MockSocialBloc();
    photos = _MockPhotosCubit();
    when(() => photos.state).thenReturn(const PhotosState());
    when(() => photos.source(any(), thumb: any(named: 'thumb')))
        .thenAnswer((_) async => null);
  });

  setUpAll(
    () => registerFallbackValue(
      TaskPhoto(
        id: '',
        taskId: '',
        ownerId: '',
        path: '',
        thumbPath: '',
        width: 1,
        height: 1,
        takenAt: DateTime(2027),
      ),
    ),
  );

  Future<void> show(WidgetTester tester, Widget home, {double text = 1}) async {
    final tasks = MockTasksBloc();
    when(() => tasks.state)
        .thenReturn(const TasksState(status: TasksStatus.loaded));
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 1000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<TasksBloc>.value(value: tasks),
          BlocProvider<SocialBloc>.value(value: social),
          BlocProvider<PersonBloc>.value(value: bloc),
          BlocProvider<PhotosCubit>.value(value: photos),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: TextScaler.linear(text),
            ),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> pump(
    WidgetTester tester,
    PersonState state, {
    List<Friend> friends = const [
      Friend(id: 'ana', displayName: 'Ana Torres', username: 'ana'),
    ],
    double text = 1,
  }) {
    when(() => bloc.state).thenReturn(state);
    when(() => social.state)
        .thenReturn(SocialState(status: SocialStatus.ready, friends: friends));
    return show(
      tester,
      FriendProfileView(id: 'ana', now: now),
      text: text,
    );
  }

  PersonState ready(
    PersonActivity activity, {
    List<FeedItem> items = const [],
    FeedCursor? next,
    FeedMore more = FeedMore.idle,
  }) => PersonState(
    status: PersonStatus.ready,
    person: person(activity),
    items: items,
    next: next,
    more: more,
  );

  testWidgets('a friend: streak, week, photos and activity', (tester) async {
    final last = [withPhoto('a'), withPhoto('b'), withPhoto('c')];
    await pump(
      tester,
      ready(shared(photos: 18, last: last), items: [task('x')]),
    );
    verify(() => bloc.add(const PersonOpened('ana'))).called(1);
    expect(find.text('Ana Torres'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('9 tasks this week'), findsOneWidget);
    expect(find.bySemanticsLabel('Monday, 4 tasks'), findsOneWidget);
    expect(find.bySemanticsLabel('Tuesday, no tasks'), findsOneWidget);
    // Saturday is yet to come.
    expect(find.bySemanticsLabel(RegExp('Saturday')), findsNothing);
    expect(find.byType(FeedPhoto), findsNWidgets(3));
    expect(find.bySemanticsLabel('See all 18 photos'), findsOneWidget);
    expect(find.text('A home I like · 12 min ago'), findsOneWidget);
    // That mark is only for me.
    expect(find.byIcon(CupertinoIcons.eye_slash), findsNothing);
  });

  testWidgets('only how many: no photos and a line per day', (tester) async {
    await pump(
      tester,
      ready(
        shared(),
        items: [
          DayItem(id: 'd', actor: ana, at: now, day: today, tasks: 5, goals: 1),
        ],
      ),
    );
    expect(find.text('5 tasks completed and 1 goal'), findsOneWidget);
    expect(find.text('Photos'), findsNothing);
    expect(find.bySemanticsLabel('Monday, 4 tasks'), findsOneWidget);
  });

  testWidgets('nothing: the totals, and one line', (tester) async {
    await pump(tester, ready(const TotalsOnly()));
    expect(find.text('12'), findsOneWidget);
    expect(find.text('9 tasks this week'), findsOneWidget);
    expect(find.text("Ana doesn't share their activity"), findsOneWidget);
    expect(find.text('Activity'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Monday')), findsNothing);
  });

  testWidgets('someone without a profile for me says only that', (
    tester,
  ) async {
    await pump(tester, const PersonState(status: PersonStatus.gone));
    expect(find.text("This profile isn't available"), findsOneWidget);
    expect(find.text('Ana Torres'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await pump(
      tester,
      const PersonState(status: PersonStatus.gone),
      friends: const [],
    );
    expect(find.text("This profile isn't available"), findsOneWidget);
  });

  testWidgets('without connection, and an error with a retry', (tester) async {
    await pump(tester, const PersonState(status: PersonStatus.offline));
    expect(find.text('Ana Torres'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.wifi_slash), findsOneWidget);
    // Not a streak of zero.
    expect(find.bySemanticsLabel(RegExp('in a row')), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await pump(tester, const PersonState(status: PersonStatus.failure));
    await tester.tap(find.text('Try again'));
    verify(() => bloc.add(const PersonRefreshed())).called(1);
  });

  testWidgets('a row opens its card, where I can react', (tester) async {
    await pump(tester, ready(shared(), items: [task('x')]));
    await tester.tap(find.text('Task x'));
    await tester.pumpAndSettle();
    expect(find.byType(FeedCard), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp('React')).last);
    await tester.pumpAndSettle();
    verify(
      () =>
          bloc.add(const PersonReacted(ActivityTarget('x'), ReactionKind.paw)),
    ).called(1);
  });

  testWidgets('the card closes when its achievement is gone', (tester) async {
    final full = ready(shared(), items: [task('x'), task('y')]);
    final less = ready(shared(), items: [task('y')]);
    await pump(tester, full);
    await tester.tap(find.text('Task x'));
    await tester.pumpAndSettle();
    expect(find.byType(FeedCard), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    bloc = _MockPersonBloc();
    final states = Stream<PersonState>.fromFuture(
      Future.delayed(const Duration(seconds: 3), () => less),
    ).asBroadcastStream();
    whenListen(bloc, states, initialState: full);
    when(() => social.state).thenReturn(
      const SocialState(
        status: SocialStatus.ready,
        friends: [Friend(id: 'ana', displayName: 'Ana Torres')],
      ),
    );
    await show(tester, FriendProfileView(id: 'ana', now: now));
    await tester.tap(find.text('Task x'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(FeedCard), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.byType(FeedCard), findsNothing);
  });

  testWidgets('a next page that failed can be asked for again', (tester) async {
    await pump(
      tester,
      ready(
        shared(),
        items: [task('x')],
        next: const FeedCursor('', 'x'),
        more: FeedMore.failed,
      ),
    );
    await tester.tap(find.text('Try again'));
    verify(() => bloc.add(const PersonEndReached())).called(1);
  });

  testWidgets('with large text the week goes under the streak', (tester) async {
    await pump(tester, ready(shared(), items: [task('x')]), text: 2);
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('9 tasks this week')).dy,
      greaterThan(tester.getBottomLeft(find.text('12')).dy - 1),
    );
  });

  testWidgets('all the photos, with a retry for a page that failed', (
    tester,
  ) async {
    final repository = _MockRepository();
    const next = FeedCursor('', 'b');
    when(() => repository.photos('ana')).thenAnswer(
      (_) async =>
          Right(FeedPage([withPhoto('a'), withPhoto('b')], next: next)),
    );
    when(() => repository.photos('ana', after: next))
        .thenAnswer((_) async => const Left(NetworkFailure()));
    final cubit = PersonPhotosCubit(repository);
    addTearDown(cubit.close);
    await cubit.load('ana');
    when(() => social.state).thenReturn(const SocialState());
    when(() => bloc.state).thenReturn(const PersonState());
    await show(
      tester,
      BlocProvider.value(
        value: cubit,
        child: const PersonPhotosView(id: 'ana', name: 'Ana Torres'),
      ),
    );
    expect(find.text('Ana Torres'), findsOneWidget);
    expect(find.byType(FeedPhoto), findsNWidgets(2));

    await cubit.load('ana');
    await tester.pump();
    when(() => repository.photos('ana', after: next))
        .thenAnswer((_) async => Right(FeedPage([withPhoto('c')])));
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(find.byType(FeedPhoto), findsNWidgets(3));
    expect(cubit.state.next, isNull);
  });
}
