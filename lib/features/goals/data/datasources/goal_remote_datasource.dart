import 'dart:async';

import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/network/guard_remote.dart';

/// Raw Supabase access for `goals`. Throws `ServerException` on a server
/// error and `NetworkException` when offline, like the task one.
abstract class GoalRemoteDataSource {
  /// My goals (RLS keeps everyone else's out), newest first.
  Future<List<Map<String, dynamic>>> fetchGoals();

  Future<void> insertGoal(Map<String, dynamic> row);

  Future<void> updateGoal(String id, Map<String, dynamic> changes);

  Future<void> deleteGoal(String id);

  /// Fires whenever my goals change remotely.
  Stream<void> changes(String userId);
}

@LazySingleton(as: GoalRemoteDataSource)
class GoalRemoteDataSourceImpl implements GoalRemoteDataSource {
  GoalRemoteDataSourceImpl(this._client);

  final SupabaseClient _client;

  @override
  Future<List<Map<String, dynamic>>> fetchGoals() => guardRemote(() async {
    final rows = await _client
        .from('goals')
        .select()
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  });

  @override
  Future<void> insertGoal(Map<String, dynamic> row) =>
      guardRemote(() => _client.from('goals').insert(row));

  @override
  Future<void> updateGoal(String id, Map<String, dynamic> changes) =>
      guardRemote(() => _client.from('goals').update(changes).eq('id', id));

  @override
  Future<void> deleteGoal(String id) =>
      guardRemote(() => _client.from('goals').delete().eq('id', id));

  @override
  Stream<void> changes(String userId) => _client
      .from('goals')
      .stream(primaryKey: ['id'])
      .eq('owner_id', userId)
      .map((_) {});
}
