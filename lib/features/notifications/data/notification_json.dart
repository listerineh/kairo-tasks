import '../domain/entities/app_notification.dart';
import '../domain/entities/notification_settings.dart';
import '../domain/notification_type.dart';

/// Server rows to entities and back.
AppNotification notificationFromJson(Map<String, dynamic> row) {
  final data = row['data'] is Map
      ? Map<String, dynamic>.from(row['data'] as Map)
      : const <String, dynamic>{};
  final actor = row['actor'] is Map
      ? Map<String, dynamic>.from(row['actor'] as Map)
      : null;
  final display = (actor?['display_name'] as String?)?.trim() ?? '';
  return AppNotification(
    id: row['id'] as String,
    type: NotificationType.fromWire(row['type'] as String?),
    createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
    actor: actor == null
        ? null
        : NotificationActor(
            id: actor['id'] as String,
            name: display.isNotEmpty
                ? display
                : actor['username'] as String? ?? '',
            photo: actor['avatar_url'] as String?,
          ),
    taskId: row['task_id'] as String?,
    taskTitle: data['task_title'] as String?,
    groupId: row['group_id'] as String?,
    groupName: data['group_name'] as String?,
    days: (data['days'] as num?)?.toInt(),
    count: (data['count'] as num?)?.toInt() ?? 1,
    read: row['read_at'] != null,
  );
}

NotificationSettings settingsFromJson(Map<String, dynamic>? row) {
  const defaults = NotificationSettings();
  if (row == null) return defaults;
  return NotificationSettings(
    tasks: NotificationLevel.fromWire(row['tasks']),
    social: NotificationLevel.fromWire(row['social']),
    streak: NotificationLevel.fromWire(row['streak']),
    focus: NotificationLevel.fromWire(row['focus']),
    quietHours: row['quiet_hours'] as bool? ?? defaults.quietHours,
    quietStart: _minute(row['quiet_start']) ?? defaults.quietStart,
    quietEnd: _minute(row['quiet_end']) ?? defaults.quietEnd,
    hideContent: row['hide_content'] as bool? ?? defaults.hideContent,
  );
}

Map<String, dynamic> settingsToJson(NotificationSettings s) => {
  'tasks': s.tasks.wire,
  'social': s.social.wire,
  'streak': s.streak.wire,
  'focus': s.focus.wire,
  'quiet_hours': s.quietHours,
  'quiet_start': _clock(s.quietStart),
  'quiet_end': _clock(s.quietEnd),
  'hide_content': s.hideContent,
};

/// `22:00:00` as Postgres sends a time.
DayMinute? _minute(Object? raw) {
  final parts = raw is String ? raw.split(':') : const <String>[];
  if (parts.length < 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  return hour == null || minute == null ? null : DayMinute.at(hour, minute);
}

String _clock(DayMinute m) =>
    '${m.hour.toString().padLeft(2, '0')}:'
    '${m.minute.toString().padLeft(2, '0')}';
