import 'dart:async';

import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/repositories/feed_repository.dart';

/// Raw access to `get_feed` and to my private channel, `feed:<my id>`.
abstract class FeedRemoteDataSource {
  Future<List<Map<String, dynamic>>> page(FeedCursor? after, int limit);

  /// An empty message each time a friend publishes something I can see.
  Stream<void> news(String me);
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
