import 'dart:async';

import 'package:kairotasks/core/errors/exceptions.dart';
import 'package:kairotasks/core/network/network_info.dart';
import 'package:kairotasks/core/session/current_user.dart';
import 'package:kairotasks/features/notifications/data/datasources/notifications_remote_datasource.dart';
import 'package:kairotasks/features/notifications/domain/entities/app_notification.dart';
import 'package:kairotasks/features/notifications/domain/entities/notification_settings.dart';
import 'package:kairotasks/features/notifications/domain/notification_type.dart';
import 'package:kairotasks/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:kairotasks/features/notifications/domain/services/local_notifier.dart';
import 'package:kairotasks/features/notifications/domain/services/notification_permission.dart';
import 'package:mocktail/mocktail.dart';

class MockCurrentUser extends Mock implements CurrentUser {}

const ana = NotificationActor(id: 'ana', name: 'Ana');

AppNotification notification(
  String id, {
  NotificationType type = NotificationType.nudge,
  DateTime? at,
  NotificationActor? actor = ana,
  String? title = 'Regar las plantas',
  int count = 1,
  int? days,
  bool read = false,
}) => AppNotification(
  id: id,
  type: type,
  createdAt: at ?? DateTime(2026, 12, 30, 10),
  actor: actor,
  taskId: 't1',
  taskTitle: title,
  count: count,
  days: days,
  read: read,
);

class FakeNetwork implements NetworkInfo {
  final changes = StreamController<bool>.broadcast();

  @override
  Future<bool> get isConnected async => true;

  @override
  Stream<bool> get onConnectionChanged => changes.stream;
}

/// The server, with a switch for the network.
class FakeRemote implements NotificationsRemoteDataSource {
  bool online = true;
  List<Map<String, dynamic>> rows = [];
  Map<String, dynamic>? settings;
  final marks = <(List<String>, DateTime)>[];
  final ticks = StreamController<void>.broadcast();

  void _check() {
    if (!online) throw const NetworkException();
  }

  @override
  Future<List<Map<String, dynamic>>> fetch() async {
    _check();
    return [for (final r in rows) Map.of(r)];
  }

  @override
  Future<void> markRead(List<String> ids, DateTime upTo) async {
    _check();
    marks.add((ids, upTo));
    for (final row in rows) {
      final at = DateTime.parse(row['created_at'] as String);
      if (ids.contains(row['id']) && !at.isAfter(upTo)) {
        row['read_at'] = '2026-12-30T12:00:00Z';
      }
    }
  }

  @override
  Stream<void> changes(String userId) => ticks.stream;

  @override
  Future<Map<String, dynamic>?> fetchSettings(String userId) async {
    _check();
    return settings;
  }

  @override
  Future<void> saveSettings(Map<String, dynamic> row) async {
    _check();
    settings = row;
  }
}

class FakeNotificationsRepository implements NotificationsRepository {
  FakeNotificationsRepository([this.current = const NotificationSettings()]);

  NotificationSettings current;
  final inbox =
      StreamController<({List<AppNotification> items, bool fresh})>.broadcast();
  final _changed = StreamController<NotificationSettings>.broadcast();
  final read = <String>[];

  @override
  Stream<({List<AppNotification> items, bool fresh})> watch() => inbox.stream;

  @override
  Future<void> markRead(List<AppNotification> items) async =>
      read.addAll(items.where((n) => !n.read).map((n) => n.id));

  @override
  Future<NotificationSettings> settings() async => current;

  @override
  Stream<NotificationSettings> watchSettings() async* {
    yield current;
    yield* _changed.stream;
  }

  @override
  Future<void> saveSettings(NotificationSettings settings) async {
    current = settings;
    _changed.add(settings);
  }
}

typedef Scheduled = ({
  NotificationType type,
  String title,
  String body,
  DateTime at,
});

/// What would be waiting in the phone, by id.
class FakeNotifier implements LocalNotifier {
  final pending = <int, Scheduled>{};

  Scheduled? of(NotificationType type) =>
      pending.values.where((s) => s.type == type).firstOrNull;

  @override
  Future<void> schedule({
    required int id,
    required NotificationType type,
    required String title,
    required String body,
    required DateTime at,
    String? taskId,
    bool exact = false,
  }) async => pending[id] = (type: type, title: title, body: body, at: at);

  @override
  Future<void> cancel(int id) async => pending.remove(id);

  @override
  Future<void> cancelAll() async => pending.clear();

  @override
  Future<void> setBadge(int count) async {}
}

class FakePermission implements NotificationPermission {
  FakePermission({this.allowed = true});

  bool allowed;

  @override
  Future<bool> granted() async => allowed;

  @override
  Future<bool> request() async => allowed = true;
}
