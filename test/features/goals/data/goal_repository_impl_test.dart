import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/database/app_database.dart';
import 'package:kairotasks/core/errors/exceptions.dart';
import 'package:kairotasks/core/network/network_info.dart';
import 'package:kairotasks/features/goals/data/datasources/goal_local_store.dart';
import 'package:kairotasks/features/goals/data/datasources/goal_remote_datasource.dart';
import 'package:kairotasks/features/goals/data/models/goal_model.dart';
import 'package:kairotasks/features/goals/data/repositories/goal_repository_impl.dart';
import 'package:kairotasks/features/goals/domain/entities/goal.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/test_database.dart';

class MockGoalRemote extends Mock implements GoalRemoteDataSource {}

class FakeNetwork implements NetworkInfo {
  final changes = StreamController<bool>.broadcast();

  @override
  Future<bool> get isConnected async => true;

  @override
  Stream<bool> get onConnectionChanged => changes.stream;
}

void main() {
  late MockGoalRemote remote;
  late AppDatabase db;
  late DriftGoalLocalStore store;
  late FakeNetwork network;
  late GoalRepositoryImpl repository;
  final now = DateTime.utc(2026, 12, 29, 9);
  const offline = NetworkException(message: 'offline');

  Map<String, dynamic> row(String id, {String? updatedAt}) => {
    'id': id,
    'owner_id': 'me',
    'title': 'Goal $id',
    'tone': 'iris',
    'due_date': '2027-01-30',
    'created_at': '2026-12-20T08:00:00.000Z',
    'updated_at': updatedAt ?? '2026-12-20T08:00:00.000Z',
  };

  setUpAll(() => registerFallbackValue(<String, dynamic>{}));

  setUp(() {
    remote = MockGoalRemote();
    db = testDatabase();
    store = DriftGoalLocalStore(db);
    network = FakeNetwork();
    var ids = 0;
    repository = GoalRepositoryImpl(
      remote,
      store,
      network,
      FakeCurrentUser(),
      clock: () => now,
      newId: () => 'local-${++ids}',
    );
    when(() => remote.changes('me')).thenAnswer((_) => const Stream.empty());
    when(() => remote.fetchGoals()).thenAnswer((_) async => [row('s1')]);
    when(() => remote.insertGoal(any())).thenAnswer((_) async {});
    when(() => remote.updateGoal(any(), any())).thenAnswer((_) async {});
    when(() => remote.deleteGoal(any())).thenAnswer((_) async {});
  });

  tearDown(() async {
    unawaited(network.changes.close());
    await db.close();
  });

  Future<List<List<Goal>>> watch() async {
    final emitted = <List<Goal>>[];
    final sub = repository.watchGoals().listen(emitted.add);
    await pumpEventQueue();
    await sub.cancel();
    return emitted;
  }

  test('maps rows and stores them for next time', () async {
    final emitted = await watch();
    final goal = emitted.last.single;
    expect(goal.id, 's1');
    expect(goal.tone, GoalTone.iris);
    expect(goal.dueDate, DateTime(2027, 1, 30));
    expect((await store.readRows('me'))!.single['id'], 's1');
  });

  test('offline with nothing stored shows no goals, not an error', () async {
    when(() => remote.fetchGoals()).thenThrow(offline);
    final emitted = await watch();
    expect(emitted, [<Goal>[]]);
  });

  test('a goal created offline shows at once and is sent later', () async {
    when(() => remote.fetchGoals()).thenThrow(offline);
    when(() => remote.insertGoal(any())).thenThrow(offline);

    final created = await repository.createGoal(
      GoalDraft(title: ' Mudarme ', dueDate: DateTime(2027, 1, 30)),
    );
    expect(created.isRight(), isTrue);
    final emitted = await watch();
    expect(emitted.first.single.title, 'Mudarme');
    expect(await store.readOutbox('me'), hasLength(1));

    // Back online: the create goes out with the device id and no local-only
    // columns.
    when(() => remote.insertGoal(any())).thenAnswer((_) async {});
    when(() => remote.fetchGoals()).thenAnswer((_) async => [row('local-1')]);
    network.changes.add(true);
    await pumpEventQueue();

    final sent =
        verify(() => remote.insertGoal(captureAny())).captured.last
            as Map<String, dynamic>;
    expect(sent['id'], 'local-1');
    expect(sent['due_date'], '2027-01-30');
    expect(sent.containsKey('created_at'), isFalse);
    expect(await store.readOutbox('me'), isEmpty);
  });

  test('an older local update loses to a newer server row', () async {
    when(
      () => remote.fetchGoals(),
    ).thenAnswer((_) async => [row('s1', updatedAt: '2026-12-29T10:00:00Z')]);
    await repository.setCompletedAt('s1', now);
    await pumpEventQueue();
    verifyNever(() => remote.updateGoal(any(), any()));
  });

  test('finishing a goal sends its local day; reopening clears it', () async {
    await repository.setCompletedAt('s1', now);
    await pumpEventQueue();
    await repository.setCompletedAt('s1', null);
    await pumpEventQueue();
    final sent = verify(() => remote.updateGoal('s1', captureAny())).captured
        .cast<Map<String, dynamic>>();
    expect(sent.first['completed_at'], now.toIso8601String());
    expect(sent.first['completed_day'], GoalModel.day(now.toLocal()));
    expect(sent.last, {'completed_at': null, 'completed_day': null});
  });

  test('archive and delete are queued and sent', () async {
    await repository.setArchived('s1', archived: true);
    await pumpEventQueue();
    final changes =
        verify(() => remote.updateGoal('s1', captureAny())).captured.single
            as Map<String, dynamic>;
    expect(changes['archived_at'], now.toIso8601String());

    await repository.deleteGoal('s1');
    await pumpEventQueue();
    verify(() => remote.deleteGoal('s1')).called(1);
  });
}
