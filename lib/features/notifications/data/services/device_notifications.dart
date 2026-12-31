import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:injectable/injectable.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../../../app/locale/locale_service.dart';
import '../../../../core/services/logger_service.dart';
import '../../../../generated/app_localizations.dart';
import '../../domain/notification_type.dart';
import '../../domain/services/local_notifier.dart';
import '../../domain/services/notification_permission.dart';

/// A notification the person tapped, on the lock screen or in the tray.
class NotificationTap extends Equatable {
  const NotificationTap({
    required this.type,
    this.notificationId,
    this.taskId,
    this.actorId,
  });

  /// From the push data or a local payload: ids only.
  factory NotificationTap.fromData(Map<String, dynamic> data) =>
      NotificationTap(
        type: NotificationType.fromWire(data['type'] as String?),
        notificationId: data['notification_id'] as String?,
        taskId: data['task_id'] as String?,
        actorId: data['actor_id'] as String?,
      );

  final NotificationType type;
  final String? notificationId;
  final String? taskId;
  final String? actorId;

  @override
  List<Object?> get props => [type, notificationId, taskId, actorId];
}

/// The phone's notification system: the local notifications plugin and
/// Firebase Messaging, the only code that touches either.
@LazySingleton()
class DeviceNotifications implements LocalNotifier, NotificationPermission {
  final _plugin = FlutterLocalNotificationsPlugin();

  // One listener (NotificationsSync); a tap that opened the app waits here
  // until it is listening.
  final _taps = StreamController<NotificationTap>();
  final _ready = Completer<void>();
  final _tokens = StreamController<String>.broadcast();

  /// An id no other notification uses.
  static const _badgeId = 7000;

  Stream<NotificationTap> get taps => _taps.stream;

  /// A new push token, whenever Firebase changes it.
  Stream<String> get tokenChanges => _tokens.stream;

  /// Firebase exists only in builds with its config file.
  bool get pushAvailable =>
      (Platform.isAndroid || Platform.isIOS) && Firebase.apps.isNotEmpty;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  /// Prepares the plugin and starts listening for taps. Called once.
  Future<void> start() async {
    try {
      tz.initializeTimeZones();
      final zone = await timeZone();
      if (zone != null) tz.setLocalLocation(tz.getLocation(zone));
      await _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          // No prompt at launch: permission is asked once signed in.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (r) => _onPayload(r.payload),
      );
      await setUpChannels();
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _onPayload(launch!.notificationResponse?.payload);
      }
    } on Exception catch (e) {
      _fail('notification.start', e);
    } finally {
      if (!_ready.isCompleted) _ready.complete();
    }
    if (!pushAvailable) return;
    // In the foreground nothing shows here: the inbox brings the same
    // notification and the app shows its banner.
    FirebaseMessaging.onMessageOpenedApp.listen(_onPush);
    FirebaseMessaging.instance.onTokenRefresh.listen(_tokens.add);
    // Not awaited: with the UIScene lifecycle on iOS it may resolve late.
    unawaited(
      FirebaseMessaging.instance.getInitialMessage().then((message) {
        if (message != null) _onPush(message);
      }),
    );
  }

  /// One Android channel per category, named in the app's language, so the
  /// phone's own settings can mute each.
  Future<void> setUpChannels() async {
    final android = _android;
    if (android == null) return;
    // The single channel of versions before 2.12.
    await android.deleteNotificationChannel('high_importance_channel');
    for (final category in NotificationCategory.values) {
      await android.createNotificationChannel(
        AndroidNotificationChannel(
          category.channelId,
          _channelName(category),
          importance: _importance(category),
        ),
      );
    }
  }

  void _onPush(RemoteMessage message) =>
      _taps.add(NotificationTap.fromData(message.data));

  void _onPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    try {
      _taps.add(
        NotificationTap.fromData(
          Map<String, dynamic>.from(jsonDecode(payload) as Map),
        ),
      );
    } on FormatException catch (e) {
      _fail('notification.payload', e);
    }
  }

  /// The phone's IANA time zone, or null when it can't be told.
  Future<String?> timeZone() async {
    try {
      return (await FlutterTimezone.getLocalTimezone()).identifier;
    } on Exception catch (e) {
      _fail('notification.timeZone', e);
      return null;
    }
  }

  /// This installation's push token, or null while there is none.
  Future<String?> pushToken() async {
    if (!pushAvailable) return null;
    if (Platform.isIOS) {
      // The APNs token arrives a moment after permission is granted and
      // getToken() fails until then. The simulator never gets one; a late
      // one comes through [tokenChanges].
      String? apns;
      for (var i = 0; i < 10 && apns == null; i++) {
        apns = await FirebaseMessaging.instance.getAPNSToken();
        if (apns == null) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }
      if (apns == null) return null;
    }
    return FirebaseMessaging.instance.getToken();
  }

  // Permission --------------------------------------------------------------

  @override
  Future<bool> granted() async {
    await _ready.future;
    final android = _android;
    if (android != null) return await android.areNotificationsEnabled() ?? true;
    final ios = await _ios?.checkPermissions();
    return ios?.isEnabled ?? false;
  }

  @override
  Future<bool> request() async {
    await _ready.future;
    final android = _android;
    if (android != null) {
      return await android.requestNotificationsPermission() ?? true;
    }
    return await _ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        ) ??
        false;
  }

  // Local notifications -------------------------------------------------------

  @override
  Future<void> schedule({
    required int id,
    required NotificationType type,
    required String title,
    required String body,
    required DateTime at,
    String? taskId,
    bool exact = false,
  }) => _guard('notification.schedule', () async {
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(at, tz.local),
      _details(type.category),
      androidScheduleMode: exact
          ? AndroidScheduleMode.inexactAllowWhileIdle
          : AndroidScheduleMode.inexact,
      payload: jsonEncode({
        'type': type.wire,
        if (taskId != null) 'task_id': taskId,
      }),
    );
  });

  @override
  Future<void> cancel(int id) =>
      _guard('notification.cancel', () => _plugin.cancel(id));

  @override
  Future<void> cancelAll() =>
      _guard('notification.cancelAll', _plugin.cancelAll);

  @override
  Future<void> setBadge(int count) => _guard('notification.badge', () async {
    // Android counts what is in the tray by itself.
    if (_ios == null || !await granted()) return;
    // Nothing shows or sounds: it only carries the number.
    await _plugin.show(
      _badgeId,
      null,
      null,
      NotificationDetails(
        iOS: DarwinNotificationDetails(
          presentAlert: false,
          presentBanner: false,
          presentList: false,
          presentSound: false,
          presentBadge: true,
          badgeNumber: count,
        ),
      ),
    );
  });

  static NotificationDetails _details(NotificationCategory category) {
    final high = _importance(category) == Importance.high;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        category.channelId,
        _channelName(category),
        importance: _importance(category),
        priority: high ? Priority.high : Priority.defaultPriority,
      ),
      iOS: DarwinNotificationDetails(threadIdentifier: category.name),
    );
  }

  static Importance _importance(NotificationCategory category) =>
      switch (category) {
        NotificationCategory.tasks ||
        NotificationCategory.social => Importance.high,
        _ => Importance.defaultImportance,
      };

  static String _channelName(NotificationCategory category) {
    final l10n = lookupAppLocalizations(LocaleService.instance.locale.value);
    return switch (category) {
      NotificationCategory.tasks => l10n.notifCategoryTasks,
      NotificationCategory.social => l10n.notifCategorySocial,
      NotificationCategory.streak => l10n.notifCategoryStreak,
      NotificationCategory.focus => l10n.notifCategoryFocus,
      NotificationCategory.system => 'Kairo',
    };
  }

  Future<void> _guard(String operation, Future<void> Function() run) async {
    await _ready.future;
    try {
      await run();
    } on Exception catch (e) {
      _fail(operation, e);
    }
  }

  // Never the title or the body: they may name a task.
  static void _fail(String operation, Object error) =>
      LoggerService.instance.error(
        'Notification call failed',
        data: {'operation': operation, 'error': error.toString()},
      );
}

/// The two ports of [DeviceNotifications], for whoever needs only one.
@module
abstract class DeviceNotificationsModule {
  @lazySingleton
  LocalNotifier localNotifier(DeviceNotifications device) => device;

  @lazySingleton
  NotificationPermission permission(DeviceNotifications device) => device;
}
