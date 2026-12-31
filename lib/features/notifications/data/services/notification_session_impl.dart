import 'dart:async';
import 'dart:io';

import 'package:injectable/injectable.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app/locale/locale_service.dart';
import '../../../../core/network/guard_remote.dart';
import '../../../../core/services/logger_service.dart';
import '../../domain/entities/notification_settings.dart';
import '../../domain/repositories/notifications_repository.dart';
import '../../domain/services/notification_session.dart';
import 'device_notifications.dart';
import 'local_scheduler.dart';

/// Registers this phone for pushes (`register_push_device`) and forgets it
/// on sign-out.
@LazySingleton(as: NotificationSession)
class NotificationSessionImpl implements NotificationSession {
  NotificationSessionImpl(
    this._client,
    this._device,
    this._scheduler,
    this._repository,
  );

  final SupabaseClient _client;
  final DeviceNotifications _device;
  final LocalScheduler _scheduler;
  final NotificationsRepository _repository;

  // Lives as long as the app (a singleton).
  // ignore: cancel_subscriptions
  StreamSubscription<String>? _tokens;
  StreamSubscription<NotificationSettings>? _settings;
  String? _registered;

  @override
  Future<void> begin() async {
    if (_client.auth.currentUser == null) return;
    _tokens ??= _device.tokenChanges.listen((t) => unawaited(_register(t)));
    try {
      await _importOldSwitches();
      // A setting changed here or on another device reaches what this phone
      // has scheduled; the first value is the one it was scheduled with.
      _settings ??= _repository
          .watchSettings()
          .distinct()
          .skip(1)
          .listen((_) => unawaited(_scheduler.refresh()));
      if (!await _device.request()) return;
      final token = await _device.pushToken();
      if (token != null) await _register(token);
    } on Exception catch (e) {
      _log('notification.begin', e);
    }
  }

  Future<void> _register(String token) async {
    if (_client.auth.currentUser == null) return;
    try {
      final version = (await PackageInfo.fromPlatform()).version;
      final zone = await _device.timeZone();
      await guardRemote(
        () => _client.rpc<void>(
          'register_push_device',
          params: {
            'p_token': token,
            'p_platform': Platform.operatingSystem,
            'p_locale': LocaleService.instance.locale.value.languageCode,
            'p_time_zone': zone,
            'p_app_version': version,
          },
        ),
      );
      _registered = token;
    } on Exception catch (e) {
      // The next launch tries again.
      _log('notification.register', e);
    }
  }

  @override
  Future<void> end() async {
    await _settings?.cancel();
    _settings = null;
    await _scheduler.forget();
    await _device.setBadge(0);
    try {
      // Registered by an earlier launch when this one had no network.
      final token =
          _registered ??
          await _device.pushToken().timeout(
            const Duration(seconds: 2),
            onTimeout: () => null,
          );
      _registered = null;
      if (token == null) return;
      await guardRemote(
        () => _client.rpc<void>(
          'unregister_push_device',
          params: {'p_token': token},
        ),
        // Signing out must not hang on this.
        timeout: const Duration(seconds: 3),
      );
    } on Exception catch (e) {
      _log('notification.unregister', e);
    }
  }

  /// The two switches of versions before 2.12, which nothing obeyed: keep
  /// what the person had chosen. The old inbox (titles included) goes.
  Future<void> _importOldSwitches() async {
    final prefs = await SharedPreferences.getInstance();
    const friends = 'friend_activity_enabled';
    const shared = 'shared_task_updates_enabled';
    final friendsOff = prefs.getBool(friends) == false;
    final sharedOff = prefs.getBool(shared) == false;
    if (friendsOff || sharedOff) {
      final now = await _repository.settings();
      await _repository.saveSettings(
        now.copyWith(
          social: friendsOff ? NotificationLevel.inApp : null,
          tasks: sharedOff ? NotificationLevel.inApp : null,
        ),
      );
    }
    for (final key in [friends, shared, 'in_app_notifications']) {
      await prefs.remove(key);
    }
  }

  static void _log(String operation, Object error) =>
      LoggerService.instance.warning(
        'Push registration',
        data: {'operation': operation, 'error': error.toString()},
      );
}
