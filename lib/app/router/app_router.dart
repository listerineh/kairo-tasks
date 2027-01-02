import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/session/current_user.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/calendar/presentation/pages/calendar_page.dart';
import '../../features/calendar/presentation/plan_request.dart';
import '../../features/dashboard/presentation/pages/today_page.dart';
import '../../features/feed/presentation/pages/feed_screen.dart';
import '../../features/feed/presentation/pages/friend_profile_page.dart';
import '../../features/feed/presentation/pages/person_photos_page.dart';
import '../../features/focus/presentation/pages/focus_page.dart';
import '../../features/goals/presentation/pages/goal_page.dart';
import '../../features/goals/presentation/pages/goals_page.dart';
import '../../features/groups/domain/entities/group_link.dart';
import '../../features/groups/presentation/pages/group_page.dart';
import '../../features/groups/presentation/pending_group_link.dart';
import '../../features/notifications/presentation/cubit/inbox_cubit.dart';
import '../../features/notifications/presentation/cubit/notification_settings_cubit.dart';
import '../../features/notifications/presentation/pages/notification_settings_page.dart';
import '../../features/notifications/presentation/pages/notifications_page.dart';
import '../../features/onboarding/presentation/pages/onboarding_page.dart';
import '../../features/profile/presentation/pages/kairo_page.dart';
import '../../features/profile/presentation/pages/profile_page.dart';
import '../../features/profile/presentation/pages/settings_page.dart';
import '../../features/safety/presentation/cubit/blocked_people_cubit.dart';
import '../../features/safety/presentation/pages/blocked_people_page.dart';
import '../../features/social/presentation/pages/friends_page.dart';
import '../../features/social/presentation/widgets/social_scope.dart';
import '../../features/streak/presentation/pages/streak_page.dart';
import '../../features/tasks/domain/entities/task_entity.dart';
import '../../features/tasks/domain/task_filter.dart';
import '../../features/tasks/presentation/pages/task_search_page.dart';
import '../di/injection.dart';
import '../gallery/gallery_page.dart';
import '../router/shell_scaffold.dart';
import 'notification_router.dart';
import 'route_names.dart';

class AppRouter {
  AppRouter._();

  static final _rootNavigatorKey = GlobalKey<NavigatorState>();

  static GoRouter create(String initialLocation) {
    final instance = GoRouter(
      navigatorKey: _rootNavigatorKey,
      initialLocation: initialLocation,
      debugLogDiagnostics: false,
      redirect: (context, state) {
        final session = Supabase.instance.client.auth.currentSession;
        final isLoggedIn = session != null;
        final isOnAuth =
            state.matchedLocation == '/login' ||
            state.matchedLocation == '/onboarding';

        // The debug gallery needs no session.
        if (state.matchedLocation == '/gallery') return null;
        // Tasks moved under Hoy; old links (notifications, login) still work.
        // Todas became Planear → Lista; old links (notifications, login,
        // `/dashboard/tasks?show=`) still land there.
        if (state.matchedLocation == '/tasks' ||
            state.matchedLocation == '/dashboard/tasks') {
          return planListLocation(
            TasksSegment.fromQuery(state.uri.queryParameters['show']),
          );
        }
        final link = getIt<PendingGroupLink>().redirect(
          state.uri,
          signedIn: isLoggedIn,
        );
        if (link != null) return link;
        if (!isLoggedIn && !isOnAuth) return '/login';
        if (isLoggedIn && isOnAuth) return '/dashboard';
        return null;
      },
      routes: [
        GoRoute(
          path: '${GroupLink.path}/:code',
          redirect: (context, state) => '/social/friends',
        ),
        GoRoute(
          path: '/login',
          name: RouteNames.login,
          builder: (context, state) => const LoginPage(),
        ),
        GoRoute(
          path: '/onboarding',
          builder: (context, state) => const OnboardingPage(),
        ),
        GoRoute(
          path: '/notifications',
          builder: (context, state) => BlocProvider.value(
            value: getIt<InboxCubit>(),
            child: NotificationsPage(
              onOpen: (n) {
                unawaited(getIt<InboxCubit>().markRead(n));
                unawaited(getIt<NotificationRouter>().openItem(n));
              },
            ),
          ),
        ),
        GoRoute(
          path: '/focus',
          builder: (context, state) =>
              FocusPage(initialTask: state.extra as TaskEntity?),
        ),
        if (kDebugMode)
          GoRoute(
            path: '/gallery',
            name: RouteNames.gallery,
            builder: (context, state) => const GalleryPage(),
          ),
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) =>
              ShellScaffold(navigationShell: navigationShell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/dashboard',
                  name: RouteNames.dashboard,
                  builder: (context, state) => const TodayPage(),
                  routes: [
                    GoRoute(
                      path: 'goals',
                      name: RouteNames.goals,
                      builder: (context, state) => const GoalsPage(),
                      routes: [
                        GoRoute(
                          path: ':id',
                          name: RouteNames.goal,
                          builder: (context, state) =>
                              GoalPage(goalId: state.pathParameters['id']!),
                        ),
                      ],
                    ),
                    GoRoute(
                      path: 'streak',
                      name: RouteNames.streak,
                      builder: (context, state) => const StreakPage(),
                    ),
                    GoRoute(
                      path: 'search',
                      name: RouteNames.search,
                      builder: (context, state) => const TaskSearchPage(),
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/calendar',
                  name: RouteNames.calendar,
                  builder: (context, state) =>
                      CalendarPage(request: PlanRequest.fromState(state)),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                ShellRoute(
                  builder: (context, state, child) => SocialScope(child: child),
                  routes: [
                    GoRoute(
                      path: '/social',
                      name: RouteNames.social,
                      builder: (context, state) => const FeedScreen(),
                      routes: [
                        GoRoute(
                          path: 'friends',
                          builder: (context, state) => const FriendsPage(),
                        ),
                        GoRoute(
                          path: 'group/:id',
                          builder: (context, state) {
                            final id = state.pathParameters['id']!;
                            return GroupPage(key: ValueKey(id), id: id);
                          },
                        ),
                        GoRoute(
                          path: 'person/:id',
                          builder: (context, state) {
                            final id = state.pathParameters['id']!;
                            return FriendProfilePage(key: ValueKey(id), id: id);
                          },
                          routes: [
                            GoRoute(
                              path: 'photos',
                              builder: (context, state) => PersonPhotosPage(
                                id: state.pathParameters['id']!,
                                name: state.extra as String?,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/profile',
                  name: RouteNames.profile,
                  builder: (context, state) => const ProfilePage(),
                  routes: [
                    GoRoute(
                      path: 'settings',
                      builder: (context, state) => const SettingsPage(),
                    ),
                    GoRoute(
                      path: 'photos',
                      builder: (context, state) =>
                          PersonPhotosPage(id: getIt<CurrentUser>().id ?? ''),
                    ),
                    GoRoute(
                      path: 'kairo',
                      name: RouteNames.kairo,
                      builder: (context, state) => const KairoPage(),
                    ),
                    GoRoute(
                      path: 'blocked',
                      builder: (context, state) => BlocProvider(
                        create: (_) {
                          final cubit = getIt<BlockedPeopleCubit>();
                          unawaited(cubit.load());
                          return cubit;
                        },
                        child: const BlockedPeoplePage(),
                      ),
                    ),
                    GoRoute(
                      path: 'notifications',
                      builder: (context, state) => BlocProvider(
                        create: (_) {
                          final cubit = getIt<NotificationSettingsCubit>();
                          unawaited(cubit.load());
                          return cubit;
                        },
                        child: const NotificationSettingsPage(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
    return instance;
  }
}
