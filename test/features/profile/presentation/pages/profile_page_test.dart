import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kairotasks/app/theme/app_theme.dart';
import 'package:kairotasks/core/network/reachability.dart';
import 'package:kairotasks/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kairotasks/features/feed/domain/entities/feed_item.dart';
import 'package:kairotasks/features/feed/domain/entities/person.dart';
import 'package:kairotasks/features/feed/presentation/bloc/person_bloc.dart';
import 'package:kairotasks/features/profile/domain/entities/profile.dart';
import 'package:kairotasks/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:kairotasks/features/profile/presentation/pages/profile_page.dart';
import 'package:kairotasks/features/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:kairotasks/generated/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

class _MockProfileCubit extends MockCubit<ProfileState>
    implements ProfileCubit {}

class _MockAuthBloc extends MockBloc<AuthEvent, AuthState>
    implements AuthBloc {}

class _MockPersonBloc extends MockBloc<PersonEvent, PersonState>
    implements PersonBloc {}

void main() {
  final now = DateTime(2027, 1, 1, 18);
  final today = DateTime(2027);
  const me = FeedActor(id: 'me', displayName: 'Sebas', isMe: true);

  late _MockProfileCubit cubit;
  late _MockPersonBloc person;
  late String? opened;

  setUp(() {
    Reachability.instance.reset();
    cubit = _MockProfileCubit();
    person = _MockPersonBloc();
    opened = null;
  });

  Future<void> pump(
    WidgetTester tester, {
    ProfileStatus status = ProfileStatus.ready,
    ActivityVisibility visibility = ActivityVisibility.counts,
  }) async {
    when(() => cubit.state).thenReturn(
      ProfileState(
        status: status,
        profile: status == ProfileStatus.ready
            ? Profile(
                id: 'me',
                displayName: 'Sebas',
                username: 'sebas',
                activityVisibility: visibility,
              )
            : null,
      ),
    );
    when(() => person.state).thenReturn(
      PersonState(
        status: PersonStatus.ready,
        // The server's, older than this phone's.
        person: Person(
          streak: 1,
          weekTasks: 9,
          activity: SharedActivity(
            // Already tomorrow in London.
            today: DateTime(2027, 1, 2),
            week: [
              for (var i = 0; i < 7; i++)
                WeekDay(DateTime(2026, 12, 28 + i), i == 4 ? 3 : 0),
            ],
          ),
        ),
        items: [
          TaskItem(
            id: 'a',
            actor: me,
            at: now,
            day: today,
            title: 'Water the plants',
          ),
          TaskItem(
            id: 'b',
            actor: me,
            at: now,
            day: today,
            title: 'See the doctor',
          ),
        ],
        unseen: const {'b'},
      ),
    );
    final auth = _MockAuthBloc();
    when(() => auth.state).thenReturn(const AuthState());
    final tasks = MockTasksBloc();
    when(() => tasks.state).thenReturn(
      TasksState(
        status: TasksStatus.loaded,
        streakDays: {today, DateTime(2026, 12, 31), DateTime(2026, 12, 30)},
      ),
    );
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 1200);
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => ProfileView(now: now),
        ),
        for (final path in [
          '/profile/settings',
          '/dashboard/streak',
          '/dashboard/goals',
          '/profile/kairo',
        ])
          GoRoute(
            path: path,
            builder: (_, state) {
              opened = state.uri.path;
              return const SizedBox();
            },
          ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<TasksBloc>.value(value: tasks),
          BlocProvider<AuthBloc>.value(value: auth),
          BlocProvider<ProfileCubit>.value(value: cubit),
          BlocProvider<PersonBloc>.value(value: person),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('is my profile, with the streak of this phone', (tester) async {
    await pump(tester);
    verify(() => person.add(const PersonOpened('me'))).called(1);
    expect(find.text('Sebas'), findsOneWidget);
    expect(find.text('@sebas'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('9 tasks this week'), findsOneWidget);
    expect(find.text('Water the plants'), findsOneWidget);
  });

  testWidgets('the day is the one of this phone', (tester) async {
    await pump(tester);
    expect(find.bySemanticsLabel('Friday, 3 tasks'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Saturday')), findsNothing);
  });

  testWidgets('marks only what my friends do not get', (tester) async {
    await pump(tester);
    expect(find.byIcon(CupertinoIcons.eye_slash), findsOneWidget);
    final row = tester.getSemantics(find.text('See the doctor'));
    expect(row.label, contains("Your friends can't see it"));
  });

  testWidgets('says what my friends get, and changes it', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Your friends only see how many'));
    await tester.pumpAndSettle();
    expect(find.text('Who sees your activity'), findsOneWidget);
  });

  testWidgets('the gear opens the settings', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(opened, '/profile/settings');
  });

  testWidgets('the streak, Kairo and the goals open their pages', (
    tester,
  ) async {
    for (final (what, path) in [
      (find.text('3'), '/dashboard/streak'),
      (find.text('Kairo'), '/profile/kairo'),
      (find.text('Goals'), '/dashboard/goals'),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await pump(tester);
      await tester.tap(what);
      await tester.pumpAndSettle();
      expect(opened, path);
    }
  });

  testWidgets('without my profile the settings are still there', (
    tester,
  ) async {
    when(() => cubit.load()).thenAnswer((_) async {});
    await pump(tester, status: ProfileStatus.failure);
    await tester.tap(find.text('Try again'));
    verify(() => cubit.load()).called(1);
    await tester.tap(find.byIcon(CupertinoIcons.gear));
    await tester.pumpAndSettle();
    expect(opened, '/profile/settings');
  });
}
