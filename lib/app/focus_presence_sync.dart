import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';

import '../core/services/preferences_service.dart';
import '../features/focus/domain/focus_session.dart';
import '../features/focus/presentation/cubit/focus_cubit.dart';
import '../features/focus/presentation/cubit/focus_state.dart';
import '../features/social/domain/services/focus_presence.dart';

/// Wires the focus timer to "En foco": while a focus round runs (not a rest,
/// not paused) and the Yo switch is on, friends see it. Lives in app/ so the
/// focus feature stays unaware of social and Realtime.
@lazySingleton
class FocusPresenceSync {
  FocusPresenceSync(this._focus, this._presence, this._prefs);

  final FocusCubit _focus;
  final FocusPresence _presence;
  final PreferencesService _prefs;

  StreamSubscription<FocusState>? _sub;
  DateTime? _shared;

  /// Starts following the timer. Safe to call more than once.
  void start() {
    if (_sub != null) return;
    _sub = _focus.stream.listen(_apply);
    _prefs.showFocus.addListener(_onPref);
    _apply(_focus.state);
  }

  /// When friends should see my round end, or null to share nothing.
  @visibleForTesting
  static DateTime? untilOf(FocusState state, {required bool enabled}) {
    if (!enabled || !state.running) return null;
    if (state.session.phase != FocusPhase.focus) return null;
    return state.session.endsAt;
  }

  void _onPref() => _apply(_focus.state);

  // Each emitted state, not the cubit's current one: states arrive
  // asynchronously and a quick start-then-pause must still be seen.
  void _apply(FocusState state) {
    final until = untilOf(state, enabled: _prefs.showFocus.value);
    if (until == _shared) return;
    _shared = until;
    unawaited(until == null ? _presence.stop() : _presence.share(until: until));
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    _sub = null;
    _prefs.showFocus.removeListener(_onPref);
  }
}
