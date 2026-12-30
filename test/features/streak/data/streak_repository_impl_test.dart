import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/database/app_database.dart';
import 'package:kairotasks/core/errors/exceptions.dart';
import 'package:kairotasks/core/network/network_info.dart';
import 'package:kairotasks/features/streak/data/datasources/streak_local_store.dart';
import 'package:kairotasks/features/streak/data/datasources/streak_remote_datasource.dart';
import 'package:kairotasks/features/streak/data/repositories/streak_repository_impl.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/test_database.dart';

class MockStreakRemote extends Mock implements StreakRemoteDataSource {}

class FakeNetwork implements NetworkInfo {
  final changes = StreamController<bool>.broadcast();

  @override
  Future<bool> get isConnected async => true;

  @override
  Stream<bool> get onConnectionChanged => changes.stream;
}

void main() {
  late MockStreakRemote remote;
  late AppDatabase db;
  late DriftStreakLocalStore store;
  late FakeNetwork network;
  late StreakRepositoryImpl repository;
  const offline = NetworkException(message: 'offline');
  final sent = <List<Map<String, dynamic>>>[];

  setUpAll(() => registerFallbackValue(<Map<String, dynamic>>[]));

  setUp(() {
    remote = MockStreakRemote();
    db = testDatabase();
    store = DriftStreakLocalStore(db);
    network = FakeNetwork();
    sent.clear();
    repository = StreakRepositoryImpl(
      remote,
      store,
      network,
      FakeCurrentUser(),
    );
    when(() => remote.fetchDays()).thenAnswer((_) async => []);
    when(() => remote.insertDays(any())).thenAnswer((i) async {
      sent.add(
        List<Map<String, dynamic>>.from(i.positionalArguments.first as List),
      );
    });
  });

  tearDown(() async {
    await network.changes.close();
    await db.close();
  });

  test('the first completion of a day is new; the second is not', () async {
    final first = await repository.recordDay(DateTime(2026, 12, 30, 9));
    final second = await repository.recordDay(DateTime(2026, 12, 30, 18));
    expect(first.getOrElse(() => false), isTrue);
    expect(second.getOrElse(() => true), isFalse);
    await repository.settled;
    expect((await store.readDays('me')).map((d) => d.day), ['2026-12-30']);
    expect(sent.single.single['day'], '2026-12-30');
  });

  test(
    'offline, the day waits and is sent when the connection returns',
    () async {
      when(() => remote.insertDays(any())).thenThrow(offline);
      await repository.recordDay(DateTime(2026, 12, 30, 9));
      await repository.settled;
      expect((await store.readDays('me')).single.synced, isFalse);

      when(() => remote.insertDays(any())).thenAnswer((_) async {});
      final watching = repository.watchDays().listen((_) {});
      network.changes.add(true);
      await pumpEventQueue();
      await repository.settled;
      expect((await store.readDays('me')).single.synced, isTrue);
      await watching.cancel();
    },
  );

  test('watching merges the server days with the device ones', () async {
    when(() => remote.fetchDays()).thenAnswer(
      (_) async => [
        {'day': '2026-12-28', 'earned_at': '2026-12-28T10:00:00.000Z'},
      ],
    );
    await repository.recordDay(DateTime(2026, 12, 30, 9));
    final emitted = <Set<DateTime>>[];
    final sub = repository.watchDays().listen(emitted.add);
    await pumpEventQueue();
    expect(emitted.last, {DateTime(2026, 12, 28), DateTime(2026, 12, 30)});
    await sub.cancel();
  });

  test('backfill runs once and only adds days', () async {
    await repository.recordDay(DateTime(2026, 12, 30, 9));
    await repository.backfill([DateTime(2026, 12, 29), DateTime(2026, 12, 30)]);
    await repository.backfill([DateTime(2026, 12, 1)]);
    expect((await store.readDays('me')).map((d) => d.day), [
      '2026-12-29',
      '2026-12-30',
    ]);
  });
}
