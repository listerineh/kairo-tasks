import 'package:shared_preferences/shared_preferences.dart';

import '../../../tasks/domain/streak.dart';

/// Remembers, on this device, which lost streak was already shown, so the
/// "se apagó la racha" screen appears once per run.
class LostStreakSeen {
  LostStreakSeen({Future<SharedPreferences> Function()? prefs})
    : _prefs = prefs ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _prefs;

  static const _key = 'streak_lost_seen';

  /// True the first time it is asked about [userId]'s run that ended on
  /// [lastDay]; every later call for the same run is false.
  Future<bool> claim(String userId, DateTime lastDay) async {
    final prefs = await _prefs();
    final value = '$userId|${Streak.dayKey(lastDay)}';
    if (prefs.getString(_key) == value) return false;
    await prefs.setString(_key, value);
    return true;
  }
}
