import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/database/app_database.dart';
import 'package:kairotasks/features/tasks/data/datasources/task_local_store.dart';
import 'package:kairotasks/features/tasks/data/sync/pending_op.dart';

import '../../../../helpers/test_database.dart';

void main() {
  late AppDatabase db;
  late DriftTaskLocalStore store;

  setUp(() {
    db = testDatabase();
    store = DriftTaskLocalStore(db);
  });

  tearDown(() => db.close());

  PendingOp op(String id, {int minute = 0}) => PendingOp(
    kind: PendingKind.update,
    taskId: id,
    at: DateTime.utc(2026, 10, 22, 9, minute, 0, 125),
    changes: {'title': id},
  );

  test('rows and outbox round-trip per user', () async {
    expect(await store.readRows('me'), isNull);
    expect(await store.readOutbox('me'), isEmpty);

    await store.writeRows('me', [
      {'id': 'b', 'title': 'B', 'due_date': '2026-10-23'},
      {'id': 'a', 'title': 'A'},
    ]);
    final delete = PendingOp(
      kind: PendingKind.delete,
      taskId: 'a',
      at: DateTime.utc(2026, 10, 22),
    );
    final share = PendingOp(
      kind: PendingKind.create,
      taskId: 'c',
      at: DateTime.utc(2026, 10, 22, 8),
      changes: const {'title': 'C'},
      shares: const ['friend'],
    );
    await store.writeOutbox('me', [delete, share]);

    // Rows come back in the order they were fetched.
    expect(await store.readRows('me'), [
      {'id': 'b', 'title': 'B', 'due_date': '2026-10-23'},
      {'id': 'a', 'title': 'A'},
    ]);
    expect(await store.readOutbox('me'), [delete, share]);
    // Another account sees nothing.
    expect(await store.readRows('someone'), isNull);
    expect(await store.readOutbox('someone'), isEmpty);
  });

  test('an empty fetch reads back as empty, not as never fetched', () async {
    await store.writeRows('me', const []);
    expect(await store.readRows('me'), isEmpty);
  });

  test('writing rows replaces the previous copy', () async {
    await store.writeRows('me', [
      {'id': 'a'},
      {'id': 'b'},
    ]);
    await store.writeRows('me', [
      {'id': 'c'},
    ]);
    expect(await store.readRows('me'), [
      {'id': 'c'},
    ]);
  });

  test('the outbox keeps its order as it drains and grows', () async {
    await store.writeOutbox('me', [op('a'), op('b')]);
    final seqs = [for (final r in await db.select(db.outboxOps).get()) r.seq];

    // Append: the existing rows are not rewritten.
    await store.writeOutbox('me', [op('a'), op('b'), op('c')]);
    final after = await db.select(db.outboxOps).get();
    expect([for (final r in after.take(2)) r.seq], seqs);

    // Drain from the front, replace one in the middle.
    await store.writeOutbox('me', [op('b', minute: 5), op('c')]);
    expect(await store.readOutbox('me'), [op('b', minute: 5), op('c')]);

    await store.writeOutbox('me', const []);
    expect(await store.readOutbox('me'), isEmpty);
  });

  test('clear forgets the user only', () async {
    await store.writeRows('me', [
      {'id': 'a'},
    ]);
    await store.writeOutbox('me', [op('a')]);
    await store.writeRows('other', [
      {'id': 'z'},
    ]);
    await store.clear('me');
    expect(await store.readRows('me'), isNull);
    expect(await store.readOutbox('me'), isEmpty);
    expect(await store.readRows('other'), [
      {'id': 'z'},
    ]);
  });
}
