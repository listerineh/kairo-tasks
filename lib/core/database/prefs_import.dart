import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../features/tasks/data/datasources/task_local_store.dart';
import '../../features/tasks/data/sync/pending_op.dart';
import '../cache/json_cache.dart';
import '../services/logger_service.dart';
import 'app_database.dart';

/// Moves the cache that V 02.03.00 and earlier kept in SharedPreferences
/// into the database, once.
///
/// Everything goes in one transaction. The old keys are removed only after
/// it commits, so a failure leaves them in place and the next launch tries
/// again; the outbox (changes not on the server yet) is never lost.
/// Writing replaces, so running twice after a crash is harmless.
class PrefsImport {
  const PrefsImport(this._db, this._tasks, this._cache);

  final AppDatabase _db;
  final TaskLocalStore _tasks;
  final JsonCache _cache;

  static const doneFlag = 'local_db_imported_v1';
  static const rowsPrefix = 'tasks_cache_v1_';
  static const outboxPrefix = 'tasks_outbox_v1_';
  static const cachePrefix = 'json_cache_v1.';

  Future<void> run() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(doneFlag) ?? false) return;
    final watch = Stopwatch()..start();
    final keys = prefs.getKeys().where(_isLegacy).toList();

    await _db.transaction(() async {
      for (final key in keys) {
        final raw = prefs.getString(key);
        final value = raw == null ? null : _decode(raw);
        if (value == null) continue;
        if (key.startsWith(rowsPrefix)) {
          await _tasks.writeRows(key.substring(rowsPrefix.length), [
            for (final r in value as List) Map<String, dynamic>.from(r as Map),
          ]);
        } else if (key.startsWith(outboxPrefix)) {
          await _tasks.writeOutbox(key.substring(outboxPrefix.length), [
            for (final o in value as List)
              PendingOp.fromJson(Map<String, dynamic>.from(o as Map)),
          ]);
        } else {
          // json_cache_v1.<uid>.<key>: user ids have no dots.
          final rest = key.substring(cachePrefix.length);
          final dot = rest.indexOf('.');
          if (dot <= 0) continue;
          await _cache.write(
            rest.substring(0, dot),
            rest.substring(dot + 1),
            value,
          );
        }
      }
    });

    await prefs.setBool(doneFlag, true);
    for (final key in keys) {
      await prefs.remove(key);
    }
    LoggerService.instance.info(
      'Imported the device cache into the database',
      data: {
        'operation': 'localDb.import',
        'keys': keys.length,
        'ms': watch.elapsedMilliseconds,
      },
    );
  }

  static bool _isLegacy(String key) =>
      key.startsWith(rowsPrefix) ||
      key.startsWith(outboxPrefix) ||
      key.startsWith(cachePrefix);

  /// A value that no longer parses is dropped rather than blocking the rest.
  static Object? _decode(String raw) {
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }
}
