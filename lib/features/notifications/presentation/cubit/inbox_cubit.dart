import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../domain/entities/app_notification.dart';
import '../../domain/notification_type.dart';
import '../../domain/repositories/notifications_repository.dart';

class InboxState extends Equatable {
  const InboxState({
    this.items = const [],
    this.loaded = false,
    this.unavailable = false,
  });

  /// Newest first.
  final List<AppNotification> items;

  /// False until the device copy or the server answered.
  final bool loaded;

  /// Nothing on the device and the server can't be reached yet.
  final bool unavailable;

  int get unread => items.where((n) => !n.read).length;

  @override
  List<Object?> get props => [items, loaded, unavailable];
}

/// My notifications, for the bell, the inbox, the icon badge and the banner.
@lazySingleton
class InboxCubit extends Cubit<InboxState> {
  InboxCubit(this._repository, {@ignoreParam DateTime Function()? clock})
    : _now = clock ?? DateTime.now,
      super(const InboxState());

  final NotificationsRepository _repository;
  final DateTime Function() _now;

  StreamSubscription<Object?>? _sub;
  final _arrivals = StreamController<AppNotification>.broadcast();

  /// The newest state the server gave; null until its first answer.
  Map<String, DateTime>? _seen;

  /// One that came while the app was open, for the banner.
  Stream<AppNotification> get arrivals => _arrivals.stream;

  /// Older than this it came while the app was away: the inbox and the
  /// phone already have it.
  static const _fresh = Duration(seconds: 30);

  /// Follows the signed-in person's inbox, from scratch.
  void follow() {
    unawaited(_sub?.cancel());
    _seen = null;
    emit(const InboxState());
    _sub = _repository.watch().listen((data) {
      if (data.fresh) _announce(data.items);
      emit(InboxState(items: data.items, loaded: true));
    }, onError: (Object _) => emit(const InboxState(unavailable: true)));
  }

  /// Signed out.
  void clear() {
    unawaited(_sub?.cancel());
    _sub = null;
    _seen = null;
    emit(const InboxState());
  }

  void _announce(List<AppNotification> items) {
    final seen = _seen;
    _seen = {for (final n in items) n.id: n.createdAt};
    if (seen == null) return;
    final cutoff = _now().subtract(_fresh);
    final newest = items.where((n) {
      final before = seen[n.id];
      return !n.read &&
          // The app is celebrating it on screen.
          n.type != NotificationType.streakMilestone &&
          n.createdAt.isAfter(cutoff) &&
          // One banner per card, not one per person who reacts to it.
          (before == null ||
              n.type != NotificationType.reaction &&
                  n.createdAt.isAfter(before));
    }).firstOrNull;
    if (newest != null) _arrivals.add(newest);
  }

  Future<void> markRead(AppNotification item) => _repository.markRead([item]);

  /// By id, for one opened from the phone's tray.
  Future<void> markReadById(String id) =>
      _repository.markRead(state.items.where((n) => n.id == id).toList());

  Future<void> markAllRead() => _repository.markRead(state.items);

  @override
  Future<void> close() async {
    await _sub?.cancel();
    await _arrivals.close();
    return super.close();
  }
}
