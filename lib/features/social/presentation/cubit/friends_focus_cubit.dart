import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../domain/services/focus_presence.dart';

/// Which friends are in a focus round now, for the "En foco" mark in Juntos.
class FriendsFocusState extends Equatable {
  const FriendsFocusState({required this.now, this.until = const {}});

  /// Friend id → when their round ends, as last reported.
  final Map<String, DateTime> until;

  /// The clock at the last refresh.
  final DateTime now;

  /// Whole minutes left for [friendId] (at least 1), or null when they are
  /// not focusing.
  int? minutesLeft(String friendId) {
    final end = until[friendId];
    if (end == null || !end.isAfter(now)) return null;
    final seconds = end.difference(now).inSeconds;
    return (seconds / 60).ceil().clamp(1, 999);
  }

  /// Friend id → minutes left, for everyone focusing now.
  Map<String, int> get focusing => {
    for (final id in until.keys)
      if (minutesLeft(id) case final m?) id: m,
  };

  FriendsFocusState copyWith({Map<String, DateTime>? until, DateTime? now}) =>
      FriendsFocusState(until: until ?? this.until, now: now ?? this.now);

  @override
  List<Object?> get props => [until, now];
}

@injectable
class FriendsFocusCubit extends Cubit<FriendsFocusState> {
  FriendsFocusCubit(
    this._presence, {
    @ignoreParam DateTime Function()? clock,
    @ignoreParam Duration refreshEvery = const Duration(seconds: 30),
  }) : _now = clock ?? DateTime.now,
       _refresh = refreshEvery,
       super(FriendsFocusState(now: (clock ?? DateTime.now)()));

  /// A cubit that already shows [until]; for goldens and widget tests.
  @visibleForTesting
  FriendsFocusCubit.seeded(
    this._presence, {
    required Map<String, DateTime> until,
    required DateTime now,
  }) : _now = (() => now),
       _refresh = Duration.zero,
       super(FriendsFocusState(now: now, until: until));

  final FocusPresence _presence;
  final DateTime Function() _now;
  final Duration _refresh;
  StreamSubscription<Map<String, DateTime>>? _sub;
  Timer? _timer;
  List<String> _watching = const [];

  /// Follows [friendIds]; a call with the same friends does nothing.
  void watch(List<String> friendIds) {
    final ids = [...friendIds]..sort();
    if (listEquals(ids, _watching)) return;
    _watching = ids;
    unawaited(_sub?.cancel());
    _timer?.cancel();
    emit(FriendsFocusState(now: _now()));
    if (ids.isEmpty) return;
    _sub = _presence
        .watch(ids)
        .listen(
          (until) => emit(state.copyWith(until: until, now: _now())),
          onError: (Object _) {},
        );
    if (_refresh > Duration.zero) {
      _timer = Timer.periodic(_refresh, (_) {
        if (!isClosed) emit(state.copyWith(now: _now()));
      });
    }
  }

  @override
  Future<void> close() async {
    _timer?.cancel();
    await _sub?.cancel();
    return super.close();
  }
}
