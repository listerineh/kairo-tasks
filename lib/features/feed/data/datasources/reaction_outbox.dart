import 'package:drift/drift.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/database/app_database.dart';

/// My reactions that wait to be sent, by card (`targetKey`): the last choice
/// for each, null to take it back.
@lazySingleton
class ReactionOutbox {
  ReactionOutbox(this._db);

  final AppDatabase _db;

  Future<Map<String, String?>> read(String userId) async {
    final rows = await (_db.select(
      _db.pendingReactions,
    )..where((t) => t.userId.equals(userId))).get();
    return {for (final r in rows) r.target: r.kind};
  }

  Future<void> put(String userId, String target, String? kind) => _db
      .into(_db.pendingReactions)
      .insertOnConflictUpdate(
        PendingReactionsCompanion.insert(
          userId: userId,
          target: target,
          kind: Value(kind),
        ),
      );

  /// Forgets a choice, unless another one took its place.
  Future<void> remove(String userId, String target, String? kind) =>
      (_db.delete(_db.pendingReactions)..where(
            (t) =>
                t.userId.equals(userId) &
                t.target.equals(target) &
                (kind == null ? t.kind.isNull() : t.kind.equals(kind)),
          ))
          .go();
}
