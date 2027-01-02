import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/network/guard_remote.dart';

/// Raw Supabase access for the inbox and its settings. Throws
/// `ServerException` on a server error and `NetworkException` offline.
abstract class NotificationsRemoteDataSource {
  Future<List<Map<String, dynamic>>> fetch();

  /// Marks [ids] read, unless they happened again after [upTo].
  Future<void> markRead(List<String> ids, DateTime upTo);

  /// Fires whenever my notifications change.
  Stream<void> changes(String userId);

  Future<Map<String, dynamic>?> fetchSettings(String userId);

  Future<void> saveSettings(Map<String, dynamic> row);
}

@LazySingleton(as: NotificationsRemoteDataSource)
class NotificationsRemoteDataSourceImpl
    implements NotificationsRemoteDataSource {
  NotificationsRemoteDataSourceImpl(this._client);

  final SupabaseClient _client;

  static const _select =
      'id, type, task_id, group_id, data, read_at, created_at, '
      'actor:profiles!notifications_actor_id_fkey'
      '(id, username, display_name, avatar_url)';

  @override
  Future<List<Map<String, dynamic>>> fetch() => guardRemote(() async {
    final rows = await _client
        .from('notifications')
        .select(_select)
        .order('created_at', ascending: false)
        .limit(200);
    return List<Map<String, dynamic>>.from(rows);
  });

  @override
  Future<void> markRead(List<String> ids, DateTime upTo) => guardRemote(
    () => _client
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .inFilter('id', ids)
        .lte('created_at', upTo.toUtc().toIso8601String())
        .isFilter('read_at', null),
  );

  @override
  Stream<void> changes(String userId) => _client
      .from('notifications')
      .stream(primaryKey: ['id'])
      .eq('user_id', userId)
      .order('created_at')
      .limit(1)
      .map((_) {});

  @override
  Future<Map<String, dynamic>?> fetchSettings(String userId) => guardRemote(
    () => _client
        .from('notification_preferences')
        .select()
        .eq('user_id', userId)
        .maybeSingle(),
  );

  @override
  Future<void> saveSettings(Map<String, dynamic> row) =>
      guardRemote(() => _client.from('notification_preferences').upsert(row));
}
