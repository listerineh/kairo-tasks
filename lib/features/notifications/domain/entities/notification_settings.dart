import 'package:equatable/equatable.dart';

import '../notification_type.dart';

/// How far the notifications of a category go.
enum NotificationLevel {
  /// On the phone and in the inbox.
  all('all'),

  /// Only in the inbox (and the banner while the app is open).
  inApp('in_app'),
  none('none');

  const NotificationLevel(this.wire);

  final String wire;

  static NotificationLevel fromWire(Object? wire) =>
      values.where((l) => l.wire == wire).firstOrNull ?? all;
}

/// A time of day, in minutes from midnight.
extension type const DayMinute(int value) {
  DayMinute.at(int hour, [int minute = 0]) : value = hour * 60 + minute;

  int get hour => value ~/ 60;
  int get minute => value % 60;
}

/// What the person chose in Yo › Notificaciones; the server obeys it for
/// pushes and this phone for local ones.
class NotificationSettings extends Equatable {
  const NotificationSettings({
    this.tasks = NotificationLevel.all,
    this.social = NotificationLevel.all,
    this.streak = NotificationLevel.all,
    this.focus = NotificationLevel.all,
    this.quietHours = true,
    this.quietStart = const DayMinute(22 * 60),
    this.quietEnd = const DayMinute(8 * 60),
    this.hideContent = false,
  });

  final NotificationLevel tasks;
  final NotificationLevel social;
  final NotificationLevel streak;
  final NotificationLevel focus;
  final bool quietHours;
  final DayMinute quietStart;
  final DayMinute quietEnd;

  /// Notifications say only that there is news, not who or what.
  final bool hideContent;

  NotificationLevel levelOf(NotificationCategory category) =>
      switch (category) {
        NotificationCategory.tasks => tasks,
        NotificationCategory.social => social,
        NotificationCategory.streak => streak,
        NotificationCategory.focus => focus,
        NotificationCategory.system => NotificationLevel.all,
      };

  NotificationSettings withLevel(
    NotificationCategory category,
    NotificationLevel level,
  ) => copyWith(
    tasks: category == NotificationCategory.tasks ? level : null,
    social: category == NotificationCategory.social ? level : null,
    streak: category == NotificationCategory.streak ? level : null,
    focus: category == NotificationCategory.focus ? level : null,
  );

  /// [time] moved to the end of the quiet hours when it falls inside them.
  DateTime afterQuiet(DateTime time) {
    final start = quietStart.value;
    final end = quietEnd.value;
    if (!quietHours || start == end) return time;
    final minute = time.hour * 60 + time.minute;
    final overnight = start > end;
    final inside = overnight
        ? minute >= start || minute < end
        : minute >= start && minute < end;
    if (!inside) return time;
    final nextDay = overnight && minute >= start ? 1 : 0;
    return time.copyWith(
      day: time.day + nextDay,
      hour: quietEnd.hour,
      minute: quietEnd.minute,
      second: 0,
      millisecond: 0,
      microsecond: 0,
    );
  }

  NotificationSettings copyWith({
    NotificationLevel? tasks,
    NotificationLevel? social,
    NotificationLevel? streak,
    NotificationLevel? focus,
    bool? quietHours,
    DayMinute? quietStart,
    DayMinute? quietEnd,
    bool? hideContent,
  }) => NotificationSettings(
    tasks: tasks ?? this.tasks,
    social: social ?? this.social,
    streak: streak ?? this.streak,
    focus: focus ?? this.focus,
    quietHours: quietHours ?? this.quietHours,
    quietStart: quietStart ?? this.quietStart,
    quietEnd: quietEnd ?? this.quietEnd,
    hideContent: hideContent ?? this.hideContent,
  );

  @override
  List<Object?> get props => [
    tasks,
    social,
    streak,
    focus,
    quietHours,
    quietStart.value,
    quietEnd.value,
    hideContent,
  ];
}
