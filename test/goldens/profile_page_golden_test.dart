import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/services/haptics_service.dart';
import 'package:kairotasks/core/services/preferences_service.dart';
import 'package:kairotasks/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kairotasks/features/feed/domain/entities/feed_item.dart';
import 'package:kairotasks/features/feed/domain/entities/person.dart';
import 'package:kairotasks/features/feed/domain/entities/reaction.dart';
import 'package:kairotasks/features/feed/presentation/bloc/person_bloc.dart';
import 'package:kairotasks/features/profile/domain/entities/profile.dart';
import 'package:kairotasks/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:kairotasks/features/profile/presentation/pages/kairo_page.dart';
import 'package:kairotasks/features/profile/presentation/pages/profile_page.dart';
import 'package:kairotasks/features/profile/presentation/pages/settings_page.dart';
import 'package:kairotasks/features/profile/presentation/widgets/activity_visibility_sheet.dart';
import 'package:kairotasks/features/tasks/domain/entities/task_entity.dart';
import 'package:kairotasks/features/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../helpers/golden.dart';
import '../helpers/mocks.dart';

class MockProfileCubit extends MockCubit<ProfileState>
    implements ProfileCubit {}

class _MockPersonBloc extends MockBloc<PersonEvent, PersonState>
    implements PersonBloc {}

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

void main() {
  // Yo reads the version even when its row is below the screen, where nothing
  // would catch the missing plugin's error.
  setUp(
    () => PackageInfo.setMockInitialValues(
      appName: 'Kairo',
      packageName: 'com.kairotasks.kairotasks',
      version: '2.0.0',
      buildNumber: '1',
      buildSignature: '',
    ),
  );

  final now = DateTime(2026, 10, 21, 10, 40);
  const profile = Profile(
    id: 'me',
    displayName: 'Sebastián Álvarez',
    username: 'listerineh',
    email: 'sebas@example.com',
    color: '#3E8A62',
    calendarPublic: true,
  );
  final tasks = [
    TaskEntity(
      id: '1',
      ownerId: 'me',
      title: 'Call the dentist',
      dueDate: DateTime(2026, 10, 21, 11),
      createdAt: DateTime(2026),
    ),
    TaskEntity(
      id: '2',
      ownerId: 'me',
      title: 'Walk',
      dueDate: DateTime(2026, 10, 21, 8),
      status: TaskStatus.completed,
      completedAt: DateTime(2026, 10, 21, 8, 30),
      createdAt: DateTime(2026),
    ),
  ];

  Widget wrap(BuildContext context, Widget child) {
    final tasksBloc = MockTasksBloc();
    when(() => tasksBloc.state)
        .thenReturn(TasksState(status: TasksStatus.loaded, tasks: tasks));
    final auth = MockAuthBloc();
    when(() => auth.state).thenReturn(const AuthState());
    // Reduced motion freezes Kairo and the entrance cascade.
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: MultiBlocProvider(
        providers: [
          BlocProvider<TasksBloc>.value(value: tasksBloc),
          BlocProvider<AuthBloc>.value(value: auth),
        ],
        child: child,
      ),
    );
  }

  const me = FeedActor(id: 'me', displayName: 'Sebastián Álvarez', isMe: true);
  final today = DateTime(2026, 10, 21);
  final person = PersonState(
    status: PersonStatus.ready,
    person: Person(
      streak: 12,
      weekTasks: 9,
      activity: SharedActivity(
        today: today,
        week: [
          for (final (i, n) in [4, 2, 3, 0, 0, 0, 0].indexed)
            WeekDay(DateTime(2026, 10, 19 + i), n),
        ],
      ),
    ),
    items: [
      TaskItem(
        id: '1',
        actor: me,
        at: now.subtract(const Duration(minutes: 12)),
        day: today,
        title: 'Water the plants',
        goalTitle: 'A home I like',
        reactions: const CardReactions(
          others: 3,
          kinds: [ReactionKind.paw, ReactionKind.cheer, ReactionKind.love],
          name: 'Ana',
        ),
      ),
      TaskItem(
        id: '2',
        actor: me,
        at: now.subtract(const Duration(hours: 2)),
        day: today,
        title: 'See the doctor',
      ),
      StreakItem(
        id: '3',
        actor: me,
        at: DateTime(2026, 10, 20, 20),
        day: DateTime(2026, 10, 20),
        days: 7,
      ),
      GoalItem(
        id: '4',
        actor: me,
        at: DateTime(2026, 10, 18, 20),
        day: DateTime(2026, 10, 18),
        title: 'Run 5K',
      ),
    ],
    unseen: const {'2'},
  );

  goldenTest(
    'profile_page',
    size: const Size(390, 1000),
    builder: (context) {
      final cubit = MockProfileCubit();
      when(() => cubit.state).thenReturn(
        const ProfileState(status: ProfileStatus.ready, profile: profile),
      );
      final bloc = _MockPersonBloc();
      when(() => bloc.state).thenReturn(person);
      return wrap(
        context,
        MultiBlocProvider(
          providers: [
            BlocProvider<ProfileCubit>.value(value: cubit),
            BlocProvider<PersonBloc>.value(value: bloc),
          ],
          child: ProfileView(now: now),
        ),
      );
    },
  );

  goldenTest(
    'settings_page',
    size: const Size(390, 1400),
    builder: (context) {
      final cubit = MockProfileCubit();
      when(() => cubit.state).thenReturn(
        const ProfileState(status: ProfileStatus.ready, profile: profile),
      );
      return wrap(
        context,
        BlocProvider<ProfileCubit>.value(
          value: cubit,
          child: SettingsView(
            preferences: PreferencesService(HapticsService()),
          ),
        ),
      );
    },
  );

  goldenTest(
    'activity_visibility_sheet',
    size: const Size(390, 480),
    builder: (context) {
      final cubit = MockProfileCubit();
      when(() => cubit.state).thenReturn(
        const ProfileState(status: ProfileStatus.ready, profile: profile),
      );
      return wrap(
        context,
        BlocProvider<ProfileCubit>.value(
          value: cubit,
          child: Scaffold(
            body: ActivityVisibilitySheet(controller: ScrollController()),
          ),
        ),
      );
    },
  );

  goldenTest(
    'kairo_page',
    size: const Size(390, 1400),
    builder: (context) => wrap(context, KairoPage(now: now, userId: 'me')),
  );
}
