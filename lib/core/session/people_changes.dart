import 'dart:async';

import 'package:injectable/injectable.dart';

/// Says that who or what I may see has changed (a block, a report), so every
/// feature that keeps a copy of other people's data reads it again.
@lazySingleton
class PeopleChanges {
  final _changes = StreamController<void>.broadcast();

  Stream<void> get stream => _changes.stream;

  void notify() => _changes.add(null);
}
