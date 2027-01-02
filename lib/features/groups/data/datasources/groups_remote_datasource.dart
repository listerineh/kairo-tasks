import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Raw calls to the functions of `20270102000001_groups.sql`.
// A class, so tests can stand in for the server.
// ignore: one_member_abstracts
abstract class GroupsRemoteDataSource {
  Future<Object?> call(String function, [Map<String, Object?> params]);
}

@LazySingleton(as: GroupsRemoteDataSource)
class GroupsRemoteDataSourceImpl implements GroupsRemoteDataSource {
  GroupsRemoteDataSourceImpl(this._client);

  final SupabaseClient _client;

  @override
  Future<Object?> call(
    String function, [
    Map<String, Object?> params = const {},
  ]) => _client.rpc<Object?>(function, params: params);
}
