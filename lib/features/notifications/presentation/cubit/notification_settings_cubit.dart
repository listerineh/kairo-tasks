import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../data/services/local_scheduler.dart';
import '../../domain/entities/notification_settings.dart';
import '../../domain/notification_type.dart';
import '../../domain/repositories/notifications_repository.dart';
import '../../domain/services/notification_permission.dart';

class NotificationSettingsState extends Equatable {
  const NotificationSettingsState({
    this.settings = const NotificationSettings(),
    this.reminders = false,
    this.allowed = true,
  });

  final NotificationSettings settings;

  /// Task reminders on this phone.
  final bool reminders;

  /// Whether the phone lets Kairo notify at all.
  final bool allowed;

  NotificationSettingsState copyWith({
    NotificationSettings? settings,
    bool? reminders,
    bool? allowed,
  }) => NotificationSettingsState(
    settings: settings ?? this.settings,
    reminders: reminders ?? this.reminders,
    allowed: allowed ?? this.allowed,
  );

  @override
  List<Object?> get props => [settings, reminders, allowed];
}

/// Yo › Notificaciones. Every change applies at once, also offline.
@injectable
class NotificationSettingsCubit extends Cubit<NotificationSettingsState> {
  NotificationSettingsCubit(this._repository, this._scheduler, this._permission)
    : super(const NotificationSettingsState());

  final NotificationsRepository _repository;
  final LocalScheduler _scheduler;
  final NotificationPermission _permission;
  StreamSubscription<NotificationSettings>? _sub;

  Future<void> load() async {
    _sub = _repository.watchSettings().listen(
      (s) => emit(state.copyWith(settings: s)),
    );
    final reminders = await _scheduler.remindersEnabled();
    if (!isClosed) emit(state.copyWith(reminders: reminders));
    await checkPermission();
  }

  Future<void> checkPermission() async {
    final allowed = await _permission.granted();
    if (!isClosed) emit(state.copyWith(allowed: allowed));
  }

  Future<void> askPermission() async {
    final allowed = await _permission.request();
    if (!isClosed) emit(state.copyWith(allowed: allowed));
  }

  Future<void> setLevel(NotificationCategory category, NotificationLevel l) =>
      _save(state.settings.withLevel(category, l));

  Future<void> setQuietHours({required bool on}) =>
      _save(state.settings.copyWith(quietHours: on));

  Future<void> setQuietRange(DayMinute start, DayMinute end) =>
      _save(state.settings.copyWith(quietStart: start, quietEnd: end));

  Future<void> setHideContent({required bool on}) =>
      _save(state.settings.copyWith(hideContent: on));

  Future<void> setReminders({required bool on}) async {
    emit(state.copyWith(reminders: on));
    if (on && !state.allowed) await askPermission();
    await _scheduler.setRemindersEnabled(value: on);
  }

  // This phone's own notifications follow too: NotificationSession listens.
  Future<void> _save(NotificationSettings settings) {
    emit(state.copyWith(settings: settings));
    return _repository.saveSettings(settings);
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
