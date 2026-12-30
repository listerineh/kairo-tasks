import 'dart:async';

import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/session/current_user.dart';
import '../../domain/services/focus_presence.dart';

/// [FocusPresence] over Supabase Realtime Presence on private channels,
/// `focus:<user id>`. Who may track and listen is decided by the policies
/// on `realtime.messages` (`20261229000006_focus_presence.sql`).
@LazySingleton(as: FocusPresence)
class RealtimeFocusPresence implements FocusPresence {
  RealtimeFocusPresence(this._client, this._user);

  final SupabaseClient _client;
  final CurrentUser _user;

  RealtimeChannel? _mine;

  static const _config = RealtimeChannelConfig(private: true);

  @override
  Future<void> share({required DateTime until}) async {
    final me = _user.id;
    if (me == null) return;
    try {
      final channel = _mine ??= await _join('focus:$me');
      await channel.track(payloadFor(until));
    } on Object {
      // Presence is a nicety: a failed share leaves the list as it is.
    }
  }

  @override
  Future<void> stop() async {
    final channel = _mine;
    _mine = null;
    if (channel == null) return;
    try {
      await channel.untrack();
      await _client.removeChannel(channel);
    } on Object {
      // The server drops our presence when the socket closes anyway.
    }
  }

  @override
  Stream<Map<String, DateTime>> watch(List<String> friendIds) {
    final channels = <RealtimeChannel>[];
    final focusing = <String, DateTime>{};
    late final StreamController<Map<String, DateTime>> controller;

    void sync(String id, RealtimeChannel channel) {
      final until = untilFrom([
        for (final state in channel.presenceState())
          for (final p in state.presences) p.payload,
      ]);
      if (until == null) {
        focusing.remove(id);
      } else {
        focusing[id] = until;
      }
      if (!controller.isClosed) controller.add(Map.unmodifiable(focusing));
    }

    controller = StreamController<Map<String, DateTime>>(
      onListen: () {
        if (_user.id == null) return;
        for (final id in friendIds.toSet()) {
          late final RealtimeChannel channel;
          channel = _client
              .channel('focus:$id', opts: _config)
              .onPresenceSync((_) => sync(id, channel))
              .onPresenceLeave((_) => sync(id, channel));
          channel.subscribe();
          channels.add(channel);
        }
      },
      onCancel: () async {
        for (final c in channels) {
          try {
            await _client.removeChannel(c);
          } on Object {
            // Already gone.
          }
        }
        channels.clear();
      },
    );
    return controller.stream;
  }

  Future<RealtimeChannel> _join(String topic) {
    final joined = Completer<RealtimeChannel>();
    final channel = _client.channel(topic, opts: _config);
    channel.subscribe((status, error) {
      if (joined.isCompleted) return;
      if (status == RealtimeSubscribeStatus.subscribed) {
        joined.complete(channel);
      } else if (status == RealtimeSubscribeStatus.channelError ||
          status == RealtimeSubscribeStatus.timedOut) {
        joined.completeError(error ?? StateError('$status'));
        unawaited(_client.removeChannel(channel));
      }
    });
    return joined.future.timeout(const Duration(seconds: 10));
  }

  /// What a focusing client tracks.
  static Map<String, dynamic> payloadFor(DateTime until) => {
    'state': 'focusing',
    'until': until.toUtc().toIso8601String(),
  };

  /// The latest focus end among [payloads] (one per device), or null when
  /// none is focusing.
  static DateTime? untilFrom(Iterable<Map<String, dynamic>> payloads) {
    DateTime? latest;
    for (final p in payloads) {
      if (p['state'] != 'focusing') continue;
      final until = DateTime.tryParse('${p['until']}');
      if (until == null) continue;
      if (latest == null || until.isAfter(latest)) latest = until;
    }
    return latest;
  }
}
