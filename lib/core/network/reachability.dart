import 'dart:async';

/// Whether the server is reachable, as one value for the whole app.
///
/// Fed by two sources: the device's connectivity ([setConnected], from
/// `NetworkInfo`) and the outcome of real requests ([reportReached] /
/// [reportUnreachable], from `guardRemote`). The second catches "lie-fi":
/// Wi-Fi that is connected but has no internet.
class Reachability {
  Reachability._();

  static final instance = Reachability._();

  final _changes = StreamController<bool>.broadcast();
  bool _connected = true;
  bool _reached = true;

  /// True unless the device is offline or the last request failed to reach
  /// the server.
  bool get online => _connected && _reached;

  /// Emits [online] each time it changes.
  Stream<bool> get changes => _changes.stream;

  void setConnected({required bool value}) {
    final before = online;
    _connected = value;
    // A new connection gets a fresh chance; the next request decides.
    if (value) _reached = true;
    _emitIfChanged(before);
  }

  void reportReached() {
    final before = online;
    _reached = true;
    _emitIfChanged(before);
  }

  void reportUnreachable() {
    final before = online;
    _reached = false;
    _emitIfChanged(before);
  }

  /// Back to the initial state, for tests.
  void reset() {
    _connected = true;
    _reached = true;
  }

  void _emitIfChanged(bool before) {
    if (online != before) _changes.add(online);
  }
}
