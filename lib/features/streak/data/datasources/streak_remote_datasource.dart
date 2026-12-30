import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/network/guard_remote.dart';

/// Raw Supabase access for `streak_days`. Throws `ServerException` on a
/// server error and `NetworkException` when offline.
abstract class StreakRemoteDataSource {
  /// My earned days (RLS keeps everyone else's out).
  Future<List<Map<String, dynamic>>> fetchDays();

  /// Inserts days; ones the server already has are skipped.
  Future<void> insertDays(List<Map<String, dynamic>> rows);
}

@LazySingleton(as: StreakRemoteDataSource)
class StreakRemoteDataSourceImpl implements StreakRemoteDataSource {
  StreakRemoteDataSourceImpl(this._client);

  final SupabaseClient _client;

  @override
  Future<List<Map<String, dynamic>>> fetchDays() => guardRemote(() async {
    final rows = await _client
        .from('streak_days')
        .select('day, earned_at')
        .order('day');
    return List<Map<String, dynamic>>.from(rows);
  });

  @override
  Future<void> insertDays(List<Map<String, dynamic>> rows) => guardRemote(
    () => _client
        .from('streak_days')
        .upsert(rows, onConflict: 'user_id,day', ignoreDuplicates: true),
  );
}
