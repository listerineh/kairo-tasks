import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/cache/json_cache.dart';
import 'package:kairotasks/core/errors/exceptions.dart';
import 'package:kairotasks/core/errors/failures.dart';
import 'package:kairotasks/core/session/people_changes.dart';
import 'package:kairotasks/features/safety/data/datasources/safety_remote_datasource.dart';
import 'package:kairotasks/features/safety/data/repositories/safety_repository_impl.dart';
import 'package:kairotasks/features/safety/domain/entities/report.dart';

import '../../helpers/mocks.dart';
import '../../helpers/test_database.dart';

class _FakeRemote implements SafetyRemoteDataSource {
  Exception? error;
  final calls = <Object?>[];

  Future<void> _call(Object? what) async {
    if (error case final e?) throw e;
    calls.add(what);
  }

  @override
  Future<List<Map<String, dynamic>>> blockedPeople() async {
    if (error case final e?) throw e;
    return [
      {'id': 'leo', 'username': 'leo', 'display_name': 'Leo'},
    ];
  }

  @override
  Future<void> block(String userId) => _call('block $userId');

  @override
  Future<void> unblock(String userId) => _call('unblock $userId');

  @override
  Future<void> report(Map<String, dynamic> params) => _call(params);
}

void main() {
  late _FakeRemote remote;
  late SafetyRepositoryImpl repo;
  late int changes;

  const photo = ReportTarget(
    kind: ReportKind.photo,
    id: 't1',
    personName: 'Leo',
  );

  setUp(() {
    final db = testDatabase();
    addTearDown(db.close);
    remote = _FakeRemote();
    changes = 0;
    final people = PeopleChanges();
    final sub = people.stream.listen((_) => changes++);
    addTearDown(sub.cancel);
    repo = SafetyRepositoryImpl(
      remote,
      FakeCurrentUser(),
      JsonCache(db),
      people,
    );
  });

  test('blocking and unblocking have everyone read again', () async {
    expect((await repo.block('leo')).isRight(), isTrue);
    expect((await repo.unblock('leo')).isRight(), isTrue);
    await pumpEventQueue();
    expect(remote.calls, ['block leo', 'unblock leo']);
    expect(changes, 2);
  });

  test('a report carries what the server asks for', () async {
    await repo.report(photo, ReportReason.other, note: 'Mi casa', block: true);
    await pumpEventQueue();
    expect(remote.calls.single, {
      'p_kind': 'photo',
      'p_target': 't1',
      'p_reason': 'other',
      'p_note': 'Mi casa',
      'p_block': true,
    });
    expect(changes, 1);
  });

  test('no connection and server errors change nothing here', () async {
    remote.error = const NetworkException(message: 'offline');
    expect(
      (await repo.block('leo')).swap().toOption().toNullable(),
      isA<NetworkFailure>(),
    );
    remote.error = const ServerException(message: 'no', code: '42501');
    expect(
      (await repo.report(
        photo,
        ReportReason.spam,
      )).swap().toOption().toNullable(),
      isA<ServerFailure>(),
    );
    remote.error = const ServerException(message: 'many', code: 'KR001');
    expect(
      await repo.report(photo, ReportReason.spam),
      const Left<Failure, Unit>(TooManyReportsFailure()),
    );
    await pumpEventQueue();
    expect(changes, 0);
  });

  test('the list is kept for when there is no connection', () async {
    await repo.blockedPeople();
    remote.error = const NetworkException(message: 'offline');
    final people = (await repo.blockedPeople()).getOrElse(() => const []);
    expect(people.single.name, 'Leo');
  });
}
