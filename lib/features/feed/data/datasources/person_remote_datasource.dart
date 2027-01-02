import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/repositories/feed_repository.dart';

/// Raw access to `get_profile_activity` and `get_profile_photos`; null for
/// someone who has no profile for me.
abstract class PersonRemoteDataSource {
  Future<Map<String, dynamic>?> page(String id, FeedCursor? after, int limit);

  Future<List<dynamic>?> photos(String id, FeedCursor? after, int limit);
}

@LazySingleton(as: PersonRemoteDataSource)
class PersonRemoteDataSourceImpl implements PersonRemoteDataSource {
  PersonRemoteDataSourceImpl(this._client);

  final SupabaseClient _client;

  @override
  Future<Map<String, dynamic>?> page(String id, FeedCursor? after, int limit) =>
      _client.rpc<Map<String, dynamic>?>(
        'get_profile_activity',
        params: _params(id, after, limit),
      );

  @override
  Future<List<dynamic>?> photos(String id, FeedCursor? after, int limit) =>
      _client.rpc<List<dynamic>?>(
        'get_profile_photos',
        params: _params(id, after, limit),
      );

  static Map<String, dynamic> _params(
    String id,
    FeedCursor? after,
    int limit,
  ) => {
    'p_user': id,
    'p_before': after?.at,
    'p_before_id': after?.id,
    'p_limit': limit,
  };
}
