// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:connectivity_plus/connectivity_plus.dart' as _i895;
import 'package:get_it/get_it.dart' as _i174;
import 'package:injectable/injectable.dart' as _i526;
import 'package:supabase_flutter/supabase_flutter.dart' as _i454;

import '../../core/cache/json_cache.dart' as _i994;
import '../../core/database/app_database.dart' as _i50;
import '../../core/database/database_module.dart' as _i827;
import '../../core/network/network_info.dart' as _i892;
import '../../core/services/haptics_service.dart' as _i239;
import '../../core/services/preferences_service.dart' as _i103;
import '../../core/session/current_user.dart' as _i369;
import '../../core/session/people_changes.dart' as _i30;
import '../../features/auth/data/datasources/auth_remote_datasource.dart'
    as _i161;
import '../../features/auth/presentation/bloc/auth_bloc.dart' as _i797;
import '../../features/calendar/data/calendar_module.dart' as _i371;
import '../../features/calendar/data/repositories/calendar_repository_impl.dart'
    as _i712;
import '../../features/calendar/domain/repositories/calendar_repository.dart'
    as _i241;
import '../../features/calendar/domain/usecases/load_friend_calendar.dart'
    as _i410;
import '../../features/calendar/domain/usecases/watch_calendar_changes.dart'
    as _i158;
import '../../features/calendar/presentation/cubit/calendar_cubit.dart'
    as _i131;
import '../../features/feed/data/datasources/feed_remote_datasource.dart'
    as _i1048;
import '../../features/feed/data/datasources/person_remote_datasource.dart'
    as _i642;
import '../../features/feed/data/datasources/reaction_outbox.dart' as _i735;
import '../../features/feed/data/repositories/feed_repository_impl.dart'
    as _i452;
import '../../features/feed/data/repositories/person_repository_impl.dart'
    as _i255;
import '../../features/feed/domain/repositories/feed_repository.dart' as _i430;
import '../../features/feed/domain/repositories/person_repository.dart'
    as _i566;
import '../../features/feed/presentation/bloc/feed_bloc.dart' as _i774;
import '../../features/feed/presentation/bloc/person_bloc.dart' as _i888;
import '../../features/feed/presentation/cubit/person_photos_cubit.dart'
    as _i275;
import '../../features/feed/presentation/cubit/reactors_cubit.dart' as _i902;
import '../../features/focus/data/notification_focus_alarm.dart' as _i295;
import '../../features/focus/domain/focus_session.dart' as _i9;
import '../../features/focus/presentation/cubit/focus_cubit.dart' as _i10;
import '../../features/goals/data/datasources/goal_local_store.dart' as _i319;
import '../../features/goals/data/datasources/goal_remote_datasource.dart'
    as _i292;
import '../../features/goals/data/repositories/goal_repository_impl.dart'
    as _i942;
import '../../features/goals/domain/repositories/goal_repository.dart' as _i112;
import '../../features/goals/presentation/bloc/goals_bloc.dart' as _i157;
import '../../features/groups/data/datasources/groups_remote_datasource.dart'
    as _i773;
import '../../features/groups/data/repositories/groups_repository_impl.dart'
    as _i485;
import '../../features/groups/data/services/share_plus_link_sharer.dart'
    as _i572;
import '../../features/groups/domain/repositories/groups_repository.dart'
    as _i137;
import '../../features/groups/domain/services/link_sharer.dart' as _i42;
import '../../features/groups/presentation/cubit/groups_cubit.dart' as _i1067;
import '../../features/groups/presentation/pending_group_link.dart' as _i566;
import '../../features/notifications/data/datasources/notifications_remote_datasource.dart'
    as _i937;
import '../../features/notifications/data/repositories/notifications_repository_impl.dart'
    as _i201;
import '../../features/notifications/data/services/device_notifications.dart'
    as _i761;
import '../../features/notifications/data/services/local_scheduler.dart'
    as _i641;
import '../../features/notifications/data/services/notification_session_impl.dart'
    as _i792;
import '../../features/notifications/domain/repositories/notifications_repository.dart'
    as _i563;
import '../../features/notifications/domain/services/local_notifier.dart'
    as _i732;
import '../../features/notifications/domain/services/notification_permission.dart'
    as _i127;
import '../../features/notifications/domain/services/notification_session.dart'
    as _i295;
import '../../features/notifications/presentation/cubit/inbox_cubit.dart'
    as _i415;
import '../../features/notifications/presentation/cubit/notification_settings_cubit.dart'
    as _i894;
import '../../features/photos/data/datasources/photo_files.dart' as _i484;
import '../../features/photos/data/datasources/photo_local_store.dart' as _i276;
import '../../features/photos/data/datasources/photo_remote_datasource.dart'
    as _i601;
import '../../features/photos/data/repositories/photo_repository_impl.dart'
    as _i972;
import '../../features/photos/data/services/native_photo_processor.dart'
    as _i570;
import '../../features/photos/domain/repositories/photo_repository.dart'
    as _i551;
import '../../features/photos/domain/services/photo_processor.dart' as _i101;
import '../../features/photos/presentation/cubit/photos_cubit.dart' as _i32;
import '../../features/profile/data/repositories/profile_repository_impl.dart'
    as _i334;
import '../../features/profile/domain/repositories/profile_repository.dart'
    as _i894;
import '../../features/profile/presentation/cubit/profile_cubit.dart' as _i36;
import '../../features/safety/data/datasources/safety_remote_datasource.dart'
    as _i286;
import '../../features/safety/data/repositories/safety_repository_impl.dart'
    as _i402;
import '../../features/safety/domain/repositories/safety_repository.dart'
    as _i1050;
import '../../features/safety/presentation/cubit/blocked_people_cubit.dart'
    as _i730;
import '../../features/social/data/repositories/friends_repository_impl.dart'
    as _i880;
import '../../features/social/data/services/realtime_focus_presence.dart'
    as _i893;
import '../../features/social/data/social_module.dart' as _i684;
import '../../features/social/domain/repositories/friends_repository.dart'
    as _i555;
import '../../features/social/domain/services/focus_presence.dart' as _i14;
import '../../features/social/domain/usecases/get_friends.dart' as _i893;
import '../../features/social/presentation/bloc/social_bloc.dart' as _i17;
import '../../features/social/presentation/cubit/friends_focus_cubit.dart'
    as _i355;
import '../../features/streak/data/datasources/streak_local_store.dart'
    as _i691;
import '../../features/streak/data/datasources/streak_remote_datasource.dart'
    as _i836;
import '../../features/streak/data/repositories/streak_repository_impl.dart'
    as _i857;
import '../../features/streak/domain/repositories/streak_repository.dart'
    as _i55;
import '../../features/tasks/data/datasources/task_local_store.dart' as _i265;
import '../../features/tasks/data/datasources/task_remote_datasource.dart'
    as _i25;
import '../../features/tasks/data/repositories/task_repository_impl.dart'
    as _i20;
import '../../features/tasks/data/services/notification_task_reminders.dart'
    as _i509;
import '../../features/tasks/data/tasks_module.dart' as _i473;
import '../../features/tasks/domain/repositories/task_repository.dart' as _i148;
import '../../features/tasks/domain/services/task_reminders.dart' as _i18;
import '../../features/tasks/domain/usecases/create_task.dart' as _i602;
import '../../features/tasks/domain/usecases/delete_task.dart' as _i840;
import '../../features/tasks/domain/usecases/set_task_completed.dart' as _i155;
import '../../features/tasks/domain/usecases/update_task.dart' as _i739;
import '../../features/tasks/domain/usecases/watch_sync_status.dart' as _i580;
import '../../features/tasks/domain/usecases/watch_tasks.dart' as _i517;
import '../../features/tasks/presentation/bloc/tasks_bloc.dart' as _i447;
import '../focus_presence_sync.dart' as _i1003;
import '../notifications_sync.dart' as _i204;
import '../router/notification_router.dart' as _i971;
import 'register_module.dart' as _i291;

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  _i174.GetIt init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) {
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    final registerModule = _$RegisterModule();
    final databaseModule = _$DatabaseModule();
    final deviceNotificationsModule = _$DeviceNotificationsModule();
    final socialModule = _$SocialModule();
    final tasksModule = _$TasksModule();
    final calendarModule = _$CalendarModule();
    gh.lazySingleton<_i454.SupabaseClient>(() => registerModule.supabaseClient);
    gh.lazySingleton<_i895.Connectivity>(() => registerModule.connectivity);
    gh.lazySingleton<_i50.AppDatabase>(() => databaseModule.appDatabase);
    gh.lazySingleton<_i239.HapticsService>(() => _i239.HapticsService());
    gh.lazySingleton<_i30.PeopleChanges>(() => _i30.PeopleChanges());
    gh.lazySingleton<_i566.PendingGroupLink>(() => _i566.PendingGroupLink());
    gh.lazySingleton<_i761.DeviceNotifications>(
      () => _i761.DeviceNotifications(),
    );
    gh.lazySingleton<_i101.PhotoProcessor>(() => _i570.NativePhotoProcessor());
    gh.lazySingleton<_i42.LinkSharer>(() => _i572.SharePlusLinkSharer());
    gh.lazySingleton<_i484.PhotoFiles>(() => _i484.DocumentsPhotoFiles());
    gh.lazySingleton<_i101.PhotoCapture>(() => _i570.ImagePickerCapture());
    gh.lazySingleton<_i732.LocalNotifier>(
      () => deviceNotificationsModule.localNotifier(
        gh<_i761.DeviceNotifications>(),
      ),
    );
    gh.lazySingleton<_i127.NotificationPermission>(
      () =>
          deviceNotificationsModule.permission(gh<_i761.DeviceNotifications>()),
    );
    gh.lazySingleton<_i937.NotificationsRemoteDataSource>(
      () => _i937.NotificationsRemoteDataSourceImpl(gh<_i454.SupabaseClient>()),
    );
    gh.lazySingleton<_i369.CurrentUser>(
      () => _i369.SupabaseCurrentUser(gh<_i454.SupabaseClient>()),
    );
    gh.lazySingleton<_i773.GroupsRemoteDataSource>(
      () => _i773.GroupsRemoteDataSourceImpl(gh<_i454.SupabaseClient>()),
    );
    gh.lazySingleton<_i642.PersonRemoteDataSource>(
      () => _i642.PersonRemoteDataSourceImpl(gh<_i454.SupabaseClient>()),
    );
    gh.lazySingleton<_i1048.FeedRemoteDataSource>(
      () => _i1048.FeedRemoteDataSourceImpl(gh<_i454.SupabaseClient>()),
    );
    gh.lazySingleton<_i25.TaskRemoteDataSource>(
      () => _i25.TaskRemoteDataSourceImpl(gh<_i454.SupabaseClient>()),
    );
    gh.lazySingleton<_i601.PhotoRemoteDataSource>(
      () => _i601.PhotoRemoteDataSourceImpl(gh<_i454.SupabaseClient>()),
    );
    gh.lazySingleton<_i836.StreakRemoteDataSource>(
      () => _i836.StreakRemoteDataSourceImpl(gh<_i454.SupabaseClient>()),
    );
    gh.lazySingleton<_i286.SafetyRemoteDataSource>(
      () => _i286.SafetyRemoteDataSourceImpl(gh<_i454.SupabaseClient>()),
    );
    gh.lazySingleton<_i892.NetworkInfo>(
      () => _i892.NetworkInfoImpl(gh<_i895.Connectivity>()),
    );
    gh.lazySingleton<_i292.GoalRemoteDataSource>(
      () => _i292.GoalRemoteDataSourceImpl(gh<_i454.SupabaseClient>()),
    );
    gh.lazySingleton<_i265.TaskLocalStore>(
      () => _i265.DriftTaskLocalStore(gh<_i50.AppDatabase>()),
    );
    gh.lazySingleton<_i103.PreferencesService>(
      () => _i103.PreferencesService(gh<_i239.HapticsService>()),
    );
    gh.lazySingleton<_i691.StreakLocalStore>(
      () => _i691.DriftStreakLocalStore(gh<_i50.AppDatabase>()),
    );
    gh.lazySingleton<_i161.AuthRemoteDataSource>(
      () => _i161.AuthRemoteDataSourceImpl(gh<_i454.SupabaseClient>()),
    );
    gh.lazySingleton<_i994.JsonCache>(
      () => _i994.JsonCache(gh<_i50.AppDatabase>()),
    );
    gh.lazySingleton<_i735.ReactionOutbox>(
      () => _i735.ReactionOutbox(gh<_i50.AppDatabase>()),
    );
    gh.lazySingleton<_i276.PhotoLocalStore>(
      () => _i276.DriftPhotoLocalStore(gh<_i50.AppDatabase>()),
    );
    gh.lazySingleton<_i319.GoalLocalStore>(
      () => _i319.DriftGoalLocalStore(gh<_i50.AppDatabase>()),
    );
    gh.lazySingleton<_i555.FriendsRepository>(
      () => _i880.FriendsRepositoryImpl(
        gh<_i454.SupabaseClient>(),
        gh<_i369.CurrentUser>(),
        gh<_i994.JsonCache>(),
        gh<_i30.PeopleChanges>(),
      ),
    );
    gh.lazySingleton<_i14.FocusPresence>(
      () => _i893.RealtimeFocusPresence(
        gh<_i454.SupabaseClient>(),
        gh<_i369.CurrentUser>(),
      ),
    );
    gh.lazySingleton<_i1050.SafetyRepository>(
      () => _i402.SafetyRepositoryImpl(
        gh<_i286.SafetyRemoteDataSource>(),
        gh<_i369.CurrentUser>(),
        gh<_i994.JsonCache>(),
        gh<_i30.PeopleChanges>(),
      ),
    );
    gh.factory<_i355.FriendsFocusCubit>(
      () => _i355.FriendsFocusCubit(gh<_i14.FocusPresence>()),
    );
    gh.lazySingleton<_i148.TaskRepository>(
      () => _i20.TaskRepositoryImpl(
        gh<_i25.TaskRemoteDataSource>(),
        gh<_i265.TaskLocalStore>(),
        gh<_i892.NetworkInfo>(),
        gh<_i369.CurrentUser>(),
      ),
    );
    gh.factory<_i893.GetFriends>(
      () => socialModule.getFriends(gh<_i555.FriendsRepository>()),
    );
    gh.lazySingleton<_i971.NotificationRouter>(
      () => _i971.NotificationRouter(gh<_i369.CurrentUser>()),
    );
    gh.lazySingleton<_i112.GoalRepository>(
      () => _i942.GoalRepositoryImpl(
        gh<_i292.GoalRemoteDataSource>(),
        gh<_i319.GoalLocalStore>(),
        gh<_i892.NetworkInfo>(),
        gh<_i369.CurrentUser>(),
      ),
    );
    gh.lazySingleton<_i551.PhotoRepository>(
      () => _i972.PhotoRepositoryImpl(
        gh<_i601.PhotoRemoteDataSource>(),
        gh<_i276.PhotoLocalStore>(),
        gh<_i484.PhotoFiles>(),
        gh<_i892.NetworkInfo>(),
        gh<_i369.CurrentUser>(),
      ),
    );
    gh.lazySingleton<_i563.NotificationsRepository>(
      () => _i201.NotificationsRepositoryImpl(
        gh<_i937.NotificationsRemoteDataSource>(),
        gh<_i994.JsonCache>(),
        gh<_i892.NetworkInfo>(),
        gh<_i369.CurrentUser>(),
      ),
    );
    gh.factory<_i17.SocialBloc>(
      () => _i17.SocialBloc(gh<_i555.FriendsRepository>()),
    );
    gh.lazySingleton<_i894.ProfileRepository>(
      () => _i334.ProfileRepositoryImpl(
        gh<_i454.SupabaseClient>(),
        gh<_i369.CurrentUser>(),
        gh<_i50.AppDatabase>(),
        gh<_i551.PhotoRepository>(),
        gh<_i994.JsonCache>(),
      ),
    );
    gh.lazySingleton<_i241.CalendarRepository>(
      () => _i712.CalendarRepositoryImpl(
        gh<_i454.SupabaseClient>(),
        gh<_i369.CurrentUser>(),
        gh<_i994.JsonCache>(),
        gh<_i30.PeopleChanges>(),
      ),
    );
    gh.lazySingleton<_i55.StreakRepository>(
      () => _i857.StreakRepositoryImpl(
        gh<_i836.StreakRemoteDataSource>(),
        gh<_i691.StreakLocalStore>(),
        gh<_i892.NetworkInfo>(),
        gh<_i369.CurrentUser>(),
      ),
    );
    gh.lazySingleton<_i137.GroupsRepository>(
      () => _i485.GroupsRepositoryImpl(
        gh<_i773.GroupsRemoteDataSource>(),
        gh<_i369.CurrentUser>(),
        gh<_i994.JsonCache>(),
      ),
    );
    gh.factory<_i32.PhotosCubit>(
      () => _i32.PhotosCubit(
        gh<_i551.PhotoRepository>(),
        gh<_i101.PhotoCapture>(),
        gh<_i101.PhotoProcessor>(),
      ),
    );
    gh.lazySingleton<_i641.LocalScheduler>(
      () => _i641.LocalScheduler(
        gh<_i732.LocalNotifier>(),
        gh<_i563.NotificationsRepository>(),
      ),
    );
    gh.factory<_i1067.GroupsCubit>(
      () => _i1067.GroupsCubit(gh<_i137.GroupsRepository>()),
    );
    gh.factory<_i517.WatchTasks>(
      () => tasksModule.watchTasks(gh<_i148.TaskRepository>()),
    );
    gh.factory<_i602.CreateTask>(
      () => tasksModule.createTask(gh<_i148.TaskRepository>()),
    );
    gh.factory<_i739.UpdateTask>(
      () => tasksModule.updateTask(gh<_i148.TaskRepository>()),
    );
    gh.factory<_i155.SetTaskCompleted>(
      () => tasksModule.setTaskCompleted(gh<_i148.TaskRepository>()),
    );
    gh.factory<_i840.DeleteTask>(
      () => tasksModule.deleteTask(gh<_i148.TaskRepository>()),
    );
    gh.factory<_i580.WatchSyncStatus>(
      () => tasksModule.watchSyncStatus(gh<_i148.TaskRepository>()),
    );
    gh.factory<_i410.LoadFriendCalendar>(
      () => calendarModule.loadFriendCalendar(gh<_i241.CalendarRepository>()),
    );
    gh.factory<_i158.WatchCalendarChanges>(
      () => calendarModule.watchCalendarChanges(gh<_i241.CalendarRepository>()),
    );
    gh.lazySingleton<_i9.FocusAlarm>(
      () => _i295.NotificationFocusAlarm(gh<_i641.LocalScheduler>()),
    );
    gh.factory<_i730.BlockedPeopleCubit>(
      () => _i730.BlockedPeopleCubit(gh<_i1050.SafetyRepository>()),
    );
    gh.lazySingleton<_i415.InboxCubit>(
      () => _i415.InboxCubit(gh<_i563.NotificationsRepository>()),
    );
    gh.factory<_i131.CalendarCubit>(
      () => _i131.CalendarCubit(
        gh<_i410.LoadFriendCalendar>(),
        gh<_i158.WatchCalendarChanges>(),
      ),
    );
    gh.factory<_i157.GoalsBloc>(
      () => _i157.GoalsBloc(gh<_i112.GoalRepository>()),
    );
    gh.factory<_i894.NotificationSettingsCubit>(
      () => _i894.NotificationSettingsCubit(
        gh<_i563.NotificationsRepository>(),
        gh<_i641.LocalScheduler>(),
        gh<_i127.NotificationPermission>(),
      ),
    );
    gh.lazySingleton<_i430.FeedRepository>(
      () => _i452.FeedRepositoryImpl(
        gh<_i1048.FeedRemoteDataSource>(),
        gh<_i369.CurrentUser>(),
        gh<_i994.JsonCache>(),
        gh<_i551.PhotoRepository>(),
        gh<_i735.ReactionOutbox>(),
      ),
    );
    gh.lazySingleton<_i10.FocusCubit>(
      () => _i10.FocusCubit(gh<_i9.FocusAlarm>()),
    );
    gh.lazySingleton<_i295.NotificationSession>(
      () => _i792.NotificationSessionImpl(
        gh<_i454.SupabaseClient>(),
        gh<_i761.DeviceNotifications>(),
        gh<_i641.LocalScheduler>(),
        gh<_i563.NotificationsRepository>(),
      ),
    );
    gh.lazySingleton<_i566.PersonRepository>(
      () => _i255.PersonRepositoryImpl(
        gh<_i642.PersonRemoteDataSource>(),
        gh<_i369.CurrentUser>(),
        gh<_i994.JsonCache>(),
        gh<_i551.PhotoRepository>(),
        gh<_i735.ReactionOutbox>(),
        gh<_i430.FeedRepository>(),
      ),
    );
    gh.factory<_i36.ProfileCubit>(
      () => _i36.ProfileCubit(gh<_i894.ProfileRepository>()),
    );
    gh.lazySingleton<_i18.TaskReminders>(
      () => _i509.NotificationTaskReminders(gh<_i641.LocalScheduler>()),
    );
    gh.factory<_i888.PersonBloc>(
      () => _i888.PersonBloc(
        gh<_i566.PersonRepository>(),
        gh<_i30.PeopleChanges>(),
      ),
    );
    gh.factory<_i447.TasksBloc>(
      () => _i447.TasksBloc(
        gh<_i517.WatchTasks>(),
        gh<_i602.CreateTask>(),
        gh<_i739.UpdateTask>(),
        gh<_i155.SetTaskCompleted>(),
        gh<_i840.DeleteTask>(),
        gh<_i18.TaskReminders>(),
        gh<_i369.CurrentUser>(),
        gh<_i55.StreakRepository>(),
      ),
    );
    gh.factory<_i902.ReactorsCubit>(
      () => _i902.ReactorsCubit(gh<_i430.FeedRepository>()),
    );
    gh.factory<_i774.FeedBloc>(
      () =>
          _i774.FeedBloc(gh<_i430.FeedRepository>(), gh<_i30.PeopleChanges>()),
    );
    gh.lazySingleton<_i204.NotificationsSync>(
      () => _i204.NotificationsSync(
        gh<_i761.DeviceNotifications>(),
        gh<_i641.LocalScheduler>(),
        gh<_i295.NotificationSession>(),
        gh<_i415.InboxCubit>(),
        gh<_i971.NotificationRouter>(),
      ),
    );
    gh.lazySingleton<_i1003.FocusPresenceSync>(
      () => _i1003.FocusPresenceSync(
        gh<_i10.FocusCubit>(),
        gh<_i14.FocusPresence>(),
        gh<_i103.PreferencesService>(),
      ),
    );
    gh.factory<_i797.AuthBloc>(
      () => _i797.AuthBloc(
        gh<_i454.SupabaseClient>(),
        gh<_i295.NotificationSession>(),
      ),
    );
    gh.factory<_i275.PersonPhotosCubit>(
      () => _i275.PersonPhotosCubit(gh<_i566.PersonRepository>()),
    );
    return this;
  }
}

class _$RegisterModule extends _i291.RegisterModule {}

class _$DatabaseModule extends _i827.DatabaseModule {}

class _$DeviceNotificationsModule extends _i761.DeviceNotificationsModule {}

class _$SocialModule extends _i684.SocialModule {}

class _$TasksModule extends _i473.TasksModule {}

class _$CalendarModule extends _i371.CalendarModule {}
