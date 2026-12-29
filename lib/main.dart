import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'app/di/injection.dart';
import 'app/focus_presence_sync.dart';
import 'app/locale/locale_service.dart';
import 'app/router/app_router.dart';
import 'app/theme/theme_service.dart';
import 'core/cache/json_cache.dart';
import 'core/constants/app_constants.dart';
import 'core/database/app_database.dart';
import 'core/database/prefs_import.dart';
import 'core/network/network_info.dart';
import 'core/network/reachability.dart';
import 'core/services/logger_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/notification_store.dart';
import 'core/services/preferences_service.dart';
import 'features/tasks/data/datasources/task_local_store.dart';

Future<void> main() async {
  // Bindings, init and runApp must share one zone, or Flutter reports a
  // zone mismatch and zone-specific config behaves inconsistently.
  await runZonedGuarded<Future<void>>(_bootstrap, _onZoneError);
}

Future<void> _bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock orientation to portrait
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Initialize Firebase and notifications
  // Firebase is only available if google-services.json /
  // GoogleService-Info.plist are present. Otherwise remote push is disabled.
  try {
    await Firebase.initializeApp();
  } catch (e) {
    if (kDebugMode) {
      debugPrint('Firebase not configured, remote push disabled: $e');
    }
  }

  await NotificationService.instance.initialize();

  // Initialize Supabase
  await Supabase.initialize(
    url: AppConstants.supabaseUrl,
    publishableKey: AppConstants.supabaseAnonKey,
  );

  // Theme and locale load once here. Locale runs after Supabase so it can
  // fall back to the language stored in the user profile.
  await ThemeService.instance.init();
  await LocaleService.instance.init();

  // Initialize logging
  await LoggerService.instance.init();
  LoggerService.instance.info('App started');

  await NotificationStore.instance.load();

  // Initialize dependency injection
  await configureDependencies();
  await getIt<PreferencesService>().load();
  // "En foco": friends see a running focus round (Yo switch, on by default).
  getIt<FocusPresenceSync>().start();

  // Move the pre-2.4 cache out of SharedPreferences before anything reads
  // tasks. A failure keeps the old keys for the next launch.
  try {
    await PrefsImport(
      getIt<AppDatabase>(),
      getIt<TaskLocalStore>(),
      getIt<JsonCache>(),
    ).run();
  } on Object catch (e) {
    // Never block launch: the old keys stay and the next launch retries.
    LoggerService.instance.error(
      'Device cache import failed',
      data: {'operation': 'localDb.import', 'error': e.toString()},
    );
  }

  // One reachability value for the app: the device's connectivity here,
  // the outcome of each request in guardRemote.
  final network = getIt<NetworkInfo>();
  Reachability.instance.setConnected(value: await network.isConnected);
  network.onConnectionChanged.listen(
    (value) => Reachability.instance.setConnected(value: value),
  );

  // Load onboarding flag and current session
  final prefs = await SharedPreferences.getInstance();
  final hasSeenOnboarding = prefs.getBool('has_seen_onboarding') ?? false;
  final session = Supabase.instance.client.auth.currentSession;
  final initialLocation = session != null
      ? '/dashboard'
      : (hasSeenOnboarding ? '/login' : '/onboarding');
  getIt.registerSingleton<GoRouter>(AppRouter.create(initialLocation));

  // Capture Flutter and platform errors
  FlutterError.onError = (details) {
    LoggerService.instance.error(
      'Flutter error',
      data: <String, dynamic>{
        'exception': details.exception.toString(),
        'stack': details.stack.toString(),
      },
    );
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    LoggerService.instance.error(
      'Platform error',
      data: <String, dynamic>{
        'error': error.toString(),
        'stack': stack.toString(),
      },
    );
    return true;
  };

  runApp(KairoApp(router: getIt<GoRouter>()));
}

void _onZoneError(Object error, StackTrace stackTrace) {
  LoggerService.instance.error(
    'Uncaught zone error',
    data: <String, dynamic>{
      'error': error.toString(),
      'stack': stackTrace.toString(),
    },
  );
}
