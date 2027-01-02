import 'dart:async';

import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/repositories/feed_repository.dart';

/// Raw access to `get_feed`, the reactions' functions and my private
/// channel, `feed:<my id>`.
abstract class FeedRemoteDataSource {
  Future<List<Map<String, dynamic>>> page(FeedCursor? after, int limit);

  /// An empty message each time a friend publishes something I can see.
  Stream<void> news(String me);

  /// Leaves my reaction on the card that [target] (the functions' own
  /// parameters) says, or takes it back when [kind] is null.
  Future<void> react(Map<String, dynamic> target, String? kind);

  Future<Map<String, dynamic>> reactors(Map<String, dynamic> target);
}

@LazySingleton(as: FeedRemoteDataSource)
class FeedRemoteDataSourceImpl implements FeedRemoteDataSource {
  FeedRemoteDataSourceImpl(this._client);

  final SupabaseClient _client;

  @override
  Future<List<Map<String, dynamic>>> page(FeedCursor? after, int limit) async =>
      List<Map<String, dynamic>>.from(
        await _client.rpc<List<dynamic>>(
          'get_feed',
          params: {
            'p_before': after?.at,
            'p_before_id': after?.id,
            'p_limit': limit,
          },
        ),
      );

  @override
  Future<void> react(Map<String, dynamic> target, String? kind) => kind == null
      ? _client.rpc<void>('remove_reaction', params: target)
      : _client.rpc<void>('set_reaction', params: {'p_kind': kind, ...target});

  @override
  Future<Map<String, dynamic>> reactors(Map<String, dynamic> target) =>
      _client.rpc<Map<String, dynamic>>('get_reactions', params: target);

  @override
  Stream<void> news(String me) {
    RealtimeChannel? channel;
    late final StreamController<void> out;
    out = StreamController<void>(
      onListen: () {
        // Who may listen is decided by the policy on `realtime.messages`
        // (`20261231000007_feed.sql`).
        channel = _client
            .channel(
              'feed:$me',
              opts: const RealtimeChannelConfig(private: true),
            )
            .onBroadcast(event: 'new', callback: (_) => out.add(null))
            .subscribe();
      },
      onCancel: () async {
        final joined = channel;
        channel = null;
        if (joined == null) return;
        try {
          await _client.removeChannel(joined);
        } on Object {
          // Already gone.
        }
      },
    );
    return out.stream;
  }
}
