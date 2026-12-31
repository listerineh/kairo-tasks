import 'dart:async';

import 'package:injectable/injectable.dart';

import '../../../../core/cache/json_cache.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/network/network_info.dart';
import '../../../../core/services/logger_service.dart';
import '../../../../core/session/current_user.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/entities/notification_settings.dart';
import '../../domain/repositories/notifications_repository.dart';
import '../datasources/notifications_remote_datasource.dart';
import '../notification_json.dart';

/// The inbox and its settings over the device cache. Marks and settings
/// apply at once and wait in the cache until the server has them.
@LazySingleton(as: NotificationsRepository)
class NotificationsRepositoryImpl implements NotificationsRepository {
  NotificationsRepositoryImpl(
    this._remote,
    this._cache,
    this._network,
    this._user,
  );

  final NotificationsRemoteDataSource _remote;
  final JsonCache _cache;
  final NetworkInfo _network;
  final CurrentUser _user;

  static const _inboxKey = 'notifications';

  /// Marks not sent yet: notification id to the time of what was seen.
  static const _marksKey = 'notifications_read';
  static const _settingsKey = 'notification_settings';
  static const _settingsPendingKey = 'notification_settings_pending';

  final _marked = StreamController<void>.broadcast();
  final _settingsChanged = StreamController<void>.broadcast();
  // Lives as long as the repository (a singleton).
  // ignore: cancel_subscriptions
  StreamSubscription<bool>? _connectivity;
  Future<void> _lock = Future.value();

  Future<T> _locked<T>(Future<T> Function() body) {
    final result = _lock.then((_) => body());
    _lock = result.then((_) {}, onError: (Object _) {});
    return result;
  }

  void _followNetwork() =>
      _connectivity ??= _network.onConnectionChanged.listen((online) {
        if (online) unawaited(_send());
      }, onError: (Object _) {});

  // Inbox -------------------------------------------------------------------

  @override
  Stream<({List<AppNotification> items, bool fresh})> watch() {
    final userId = _user.id;
    if (userId == null) return Stream.value((items: const [], fresh: false));
    _followNetwork();
    final subscriptions = <StreamSubscription<void>>[];
    late final StreamController<({List<AppNotification> items, bool fresh})>
    out;

    Future<void> emit({required bool fresh}) async {
      final rows = _rows(await _cache.read(userId, _inboxKey));
      if (rows == null || out.isClosed) return;
      final items = _overlay(rows, await _marks(userId));
      if (!out.isClosed) out.add((items: items, fresh: fresh));
    }

    // The device copy stays on screen; with none, the screen must know.
    Future<void> failed(Exception e) async {
      final nothing = await _cache.read(userId, _inboxKey) == null;
      if (nothing && !out.isClosed) out.addError(e);
    }

    Future<void> refresh() async {
      try {
        await _cache.write(userId, _inboxKey, await _remote.fetch());
        await emit(fresh: true);
      } on NetworkException catch (e) {
        await failed(e);
      } on ServerException catch (e) {
        _log('notifications.refresh', e.message);
        await failed(e);
      }
    }

    out = StreamController(
      onListen: () {
        unawaited(() async {
          await emit(fresh: false);
          await _send();
          await refresh();
        }());
        subscriptions
          ..add(
            _remote
                .changes(userId)
                .listen((_) => unawaited(refresh()), onError: (Object _) {}),
          )
          ..add(
            _network.onConnectionChanged.listen((online) {
              if (online) unawaited(refresh());
            }, onError: (Object _) {}),
          )
          ..add(_marked.stream.listen((_) => unawaited(emit(fresh: false))));
      },
      onCancel: () async {
        for (final s in subscriptions) {
          await s.cancel();
        }
        unawaited(out.close());
      },
    );
    return out.stream;
  }

  static List<Map<String, dynamic>>? _rows(Object? raw) => raw is List
      ? [for (final r in raw) Map<String, dynamic>.from(r as Map)]
      : null;

  static List<AppNotification> _overlay(
    List<Map<String, dynamic>> rows,
    Map<String, String> marks,
  ) => [
    for (final row in rows)
      notificationFromJson({
        ...row,
        if (_covers(marks[row['id']], row['created_at'] as String))
          'read_at': row['read_at'] ?? marks[row['id']],
      }),
  ];

  /// Whether a mark still counts: not if it happened again since.
  static bool _covers(String? seen, String createdAt) =>
      seen != null && !DateTime.parse(createdAt).isAfter(DateTime.parse(seen));

  Future<Map<String, String>> _marks(String userId) async {
    final raw = await _cache.read(userId, _marksKey);
    return raw is Map ? Map<String, String>.from(raw) : {};
  }

  @override
  Future<void> markRead(List<AppNotification> items) async {
    final userId = _user.id;
    final unread = items.where((n) => !n.read).toList();
    if (userId == null || unread.isEmpty) return;
    // One time for the batch (the newest), so it is sent in one request.
    // It is the server's time: this phone's clock may be off.
    final newest = unread
        .map((n) => n.createdAt)
        .reduce((a, b) => a.isAfter(b) ? a : b)
        .toUtc()
        .toIso8601String();
    await _locked(() async {
      await _cache.write(userId, _marksKey, {
        ...await _marks(userId),
        for (final n in unread) n.id: newest,
      });
    });
    _marked.add(null);
    unawaited(_send());
  }

  // Settings ----------------------------------------------------------------

  @override
  Future<NotificationSettings> settings() async {
    final userId = _user.id;
    if (userId == null) return const NotificationSettings();
    final raw = await _cache.read(userId, _settingsKey);
    return settingsFromJson(raw is Map ? Map<String, dynamic>.from(raw) : null);
  }

  @override
  Stream<NotificationSettings> watchSettings() async* {
    _followNetwork();
    yield await settings();
    final userId = _user.id;
    if (userId == null) return;
    unawaited(_refreshSettings(userId));
    // Not `await for`: cancelling would wait for the next change, forever.
    yield* _settingsChanged.stream.asyncMap((_) => settings());
  }

  Future<void> _refreshSettings(String userId) async {
    await _send();
    try {
      final row = await _remote.fetchSettings(userId);
      await _locked(() async {
        // A choice still waiting to be sent wins.
        if (await _cache.read(userId, _settingsPendingKey) == true) return;
        await _cache.write(userId, _settingsKey, row);
      });
      _settingsChanged.add(null);
    } on NetworkException {
      // The device copy stays.
    } on ServerException catch (e) {
      _log('notifications.settings', e.message);
    }
  }

  @override
  Future<void> saveSettings(NotificationSettings settings) async {
    final userId = _user.id;
    if (userId == null) return;
    await _locked(() async {
      await _cache.write(userId, _settingsKey, settingsToJson(settings));
      await _cache.write(userId, _settingsPendingKey, true);
    });
    _settingsChanged.add(null);
    unawaited(_send());
  }

  // Sending -----------------------------------------------------------------

  /// Sends what is waiting; whatever fails for lack of network stays.
  Future<void> _send() async {
    final userId = _user.id;
    if (userId == null) return;
    try {
      await _sendMarks(userId);
      await _sendSettings(userId);
    } on NetworkException {
      return;
    } on ServerException catch (e) {
      _log('notifications.send', e.message);
    }
  }

  Future<void> _sendMarks(String userId) async {
    final marks = await _marks(userId);
    for (final seen in marks.values.toSet()) {
      await _remote.markRead([
        for (final m in marks.entries)
          if (m.value == seen) m.key,
      ], DateTime.parse(seen));
    }
    if (marks.isEmpty) return;
    await _locked(() async {
      // Keep the copy right before dropping the marks that made it so.
      final rows = _rows(await _cache.read(userId, _inboxKey));
      if (rows != null) {
        await _cache.write(userId, _inboxKey, [
          for (final row in rows)
            {
              ...row,
              if (_covers(marks[row['id']], row['created_at'] as String))
                'read_at': row['read_at'] ?? marks[row['id']],
            },
        ]);
      }
      final now = await _marks(userId);
      await _cache.write(userId, _marksKey, {
        for (final m in now.entries)
          if (marks[m.key] != m.value) m.key: m.value,
      });
    });
  }

  Future<void> _sendSettings(String userId) async {
    if (await _cache.read(userId, _settingsPendingKey) != true) return;
    final sent = await settings();
    await _remote.saveSettings({
      ...settingsToJson(sent),
      'user_id': userId,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
    await _locked(() async {
      if (await settings() == sent) {
        await _cache.write(userId, _settingsPendingKey, false);
      }
    });
  }

  static void _log(String operation, String detail) =>
      LoggerService.instance.warning(
        'Notifications sync',
        data: {'operation': operation, 'detail': detail},
      );
}
