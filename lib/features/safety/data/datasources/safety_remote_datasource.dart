import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Raw calls to the blocking and reporting functions.
abstract class SafetyRemoteDataSource {
  Future<List<Map<String, dynamic>>> blockedPeople();

  Future<void> block(String userId);

  Future<void> unblock(String userId);

  Future<void> report(Map<String, dynamic> params);
}

@LazySingleton(as: SafetyRemoteDataSource)
class SafetyRemoteDataSourceImpl implements SafetyRemoteDataSource {
  SafetyRemoteDataSourceImpl(this._client);

  final SupabaseClient _client;

  @override
  Future<List<Map<String, dynamic>>> blockedPeople() async =>
      List<Map<String, dynamic>>.from(
        await _client.rpc<List<dynamic>>('blocked_people'),
      );

  @override
  Future<void> block(String userId) =>
      _client.rpc<void>('block_person', params: {'p_user': userId});

  @override
  Future<void> unblock(String userId) =>
      _client.rpc<void>('unblock_person', params: {'p_user': userId});

  @override
  Future<void> report(Map<String, dynamic> params) =>
      _client.rpc<void>('report_content', params: params);
}
