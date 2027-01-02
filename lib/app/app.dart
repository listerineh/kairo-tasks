import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:kairotasks/generated/app_localizations.dart';

import '../core/services/preferences_service.dart';
import '../core/session/current_user.dart';
import '../core/session/people_changes.dart';
import '../features/auth/presentation/bloc/auth_bloc.dart';
import '../features/feed/domain/repositories/feed_repository.dart';
import '../features/feed/domain/repositories/person_repository.dart';
import '../features/goals/domain/goal_progress.dart';
import '../features/goals/presentation/bloc/goals_bloc.dart';
import '../features/goals/presentation/widgets/goal_complete.dart';
import '../features/groups/domain/repositories/groups_repository.dart';
import '../features/notifications/presentation/cubit/inbox_cubit.dart';
import '../features/notifications/presentation/widgets/in_app_banner.dart';
import '../features/photos/presentation/cubit/photos_cubit.dart';
import '../features/streak/data/datasources/lost_streak_seen.dart';
import '../features/streak/presentation/widgets/streak_celebration.dart';
import '../features/streak/presentation/widgets/streak_lost.dart';
import '../features/tasks/domain/streak.dart';
import '../features/tasks/presentation/bloc/tasks_bloc.dart';
import '../features/tasks/presentation/widgets/task_form_sheet.dart';
import 'di/injection.dart';
import 'locale/locale_service.dart';
import 'people_changes_sync.dart';
import 'router/notification_router.dart';
import 'theme/app_theme.dart';
import 'theme/theme_service.dart';

class KairoApp extends StatelessWidget {
  const KairoApp({required this.router, super.key});

  /// Created once in `main` and shared through DI, so locale or theme
  /// changes never rebuild the navigation stack.
  final GoRouter router;

  static final _lostSeen = LostStreakSeen();

  /// Once per lost run: "Ups, se apagó la racha".
  Future<void> _maybeShowLost(Set<DateTime> days) async {
    final lost = Streak.lostRun(days, DateTime.now());
    final userId = getIt<CurrentUser>().id;
    if (lost == null || userId == null) return;
    if (!await _lostSeen.claim(userId, lost.lastDay)) return;
    final navContext = router.routerDelegate.navigatorKey.currentContext;
    if (navContext == null || !navContext.mounted) return;
    await showStreakLost(
      navContext,
      lost.length,
      onStart: () => unawaited(showTaskForm(navContext)),
      onOpenStreak: () => unawaited(router.push('/dashboard/streak')),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Set by the deletion listener's listenWhen, which sees both states.
    String? deletedTaskId;
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => getIt<AuthBloc>()..add(const AuthCheckRequested()),
        ),
        BlocProvider(
          create: (_) => getIt<TasksBloc>()..add(const TasksLoadRequested()),
        ),
        BlocProvider(
          create: (_) => getIt<GoalsBloc>()..add(const GoalsLoadRequested()),
        ),
        BlocProvider(create: (_) => getIt<PhotosCubit>()..load()),
      ],
      child: MultiBlocListener(
        listeners: [
          // Tasks load at startup, before a session may exist; load them
          // again whenever someone signs in.
          BlocListener<AuthBloc, AuthState>(
            listenWhen: (previous, current) =>
                current.status == AuthStatus.authenticated &&
                previous.user?.id != current.user?.id,
            listener: (context, _) {
              context.read<TasksBloc>().add(const TasksLoadRequested());
              context.read<GoalsBloc>().add(const GoalsLoadRequested());
              context.read<PhotosCubit>().load();
              getIt<InboxCubit>().follow();
            },
          ),
          BlocListener<AuthBloc, AuthState>(
            listenWhen: (previous, current) =>
                current.status == AuthStatus.unauthenticated &&
                previous.status != current.status,
            listener: (_, _) => getIt<InboxCubit>().clear(),
          ),
          // A deleted task takes its photo with it, once the undo window
          // has passed and the task is really gone.
          BlocListener<TasksBloc, TasksState>(
            listenWhen: (previous, current) {
              final gone = previous.pendingDeletion;
              if (gone == null ||
                  current.pendingDeletion?.id == gone.id ||
                  current.tasks.any((t) => t.id == gone.id)) {
                return false;
              }
              deletedTaskId = gone.id;
              return true;
            },
            listener: (context, _) {
              if (deletedTaskId case final id?) {
                unawaited(context.read<PhotosCubit>().remove(id));
              }
              deletedTaskId = null;
            },
          ),
          // Goals follow the task list: progress and achievements.
          BlocListener<TasksBloc, TasksState>(
            listenWhen: (previous, current) =>
                current.status == TasksStatus.loaded &&
                (previous.tasks != current.tasks ||
                    previous.status != current.status),
            listener: (context, state) =>
                context.read<GoalsBloc>().add(GoalsTasksChanged(state.tasks)),
          ),
          BlocListener<GoalsBloc, GoalsState>(
            listenWhen: (previous, current) =>
                current.achieved != null &&
                previous.achieved != current.achieved,
            listener: (context, state) {
              final goal = state.achieved!;
              final navigator = router.routerDelegate.navigatorKey.currentState;
              if (navigator != null && navigator.mounted) {
                final tasks = context.read<TasksBloc>().state.tasks;
                unawaited(
                  showGoalComplete(
                    navigator.context,
                    goal: goal,
                    total: progressOf(goal, tasks).total,
                  ),
                );
              }
              context.read<GoalsBloc>().add(const GoalAchievementSeen());
            },
          ),
          BlocListener<TasksBloc, TasksState>(
            listenWhen: (previous, current) =>
                current.streakToCelebrate != null &&
                previous.streakToCelebrate != current.streakToCelebrate,
            listener: (context, state) {
              final navigator = router.routerDelegate.navigatorKey.currentState;
              if (navigator != null && navigator.mounted) {
                unawaited(
                  showStreakCelebration(
                    navigator.context,
                    state.streakToCelebrate!,
                    onOpenStreak: () =>
                        unawaited(router.push('/dashboard/streak')),
                  ),
                );
              }
              context.read<TasksBloc>().add(
                const TasksClearStreakCelebration(),
              );
            },
          ),
          BlocListener<TasksBloc, TasksState>(
            listenWhen: (previous, current) =>
                previous.streakDays != current.streakDays,
            listener: (context, state) =>
                unawaited(_maybeShowLost(state.streakDays)),
          ),
        ],
        child: PeopleChangesSync(
          changes: getIt<PeopleChanges>(),
          feed: getIt<FeedRepository>(),
          profiles: getIt<PersonRepository>(),
          groups: getIt<GroupsRepository>(),
          child: ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeService.instance.themeMode,
            builder: (context, themeMode, _) => ValueListenableBuilder<Locale>(
              valueListenable: LocaleService.instance.locale,
              builder: (context, locale, _) => MaterialApp.router(
                title: 'Kairo',
                debugShowCheckedModeBanner: false,
                theme: AppTheme.light,
                darkTheme: AppTheme.dark,
                themeMode: themeMode,
                routerConfig: router,
                locale: locale,
                localizationsDelegates:
                    AppLocalizations.localizationsDelegates +
                    [
                      GlobalMaterialLocalizations.delegate,
                      GlobalWidgetsLocalizations.delegate,
                      GlobalCupertinoLocalizations.delegate,
                    ],
                supportedLocales: const [Locale('es'), Locale('en')],
                // Status bar icons follow the theme; a dark screen (Focus)
                // sets its own region on top.
                builder: (context, child) =>
                    AnnotatedRegion<SystemUiOverlayStyle>(
                      value: Theme.of(context).brightness == Brightness.dark
                          ? SystemUiOverlayStyle.light
                          : SystemUiOverlayStyle.dark,
                      child: _WithPreferences(
                        child: InAppBannerHost(
                          arrivals: getIt<InboxCubit>().arrivals,
                          isQuiet: () => const {
                            '/focus',
                            '/notifications',
                          }.contains(getIt<NotificationRouter>().location),
                          onOpen: (n) {
                            unawaited(getIt<InboxCubit>().markRead(n));
                            unawaited(getIt<NotificationRouter>().openItem(n));
                          },
                          child: child!,
                        ),
                      ),
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Applies the in-app accessibility preferences (reduce motion, text size)
/// on top of the system ones.
class _WithPreferences extends StatelessWidget {
  const _WithPreferences({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final prefs = registeredPreferences;
    if (prefs == null) return child;
    return ListenableBuilder(
      listenable: Listenable.merge([prefs.reduceMotion, prefs.textScale]),
      builder: (context, _) =>
          MediaQuery(data: prefs.apply(MediaQuery.of(context)), child: child),
    );
  }
}
