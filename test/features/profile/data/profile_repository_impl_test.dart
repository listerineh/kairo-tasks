import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/cache/json_cache.dart';
import 'package:kairotasks/core/database/app_database.dart';
import 'package:kairotasks/features/photos/domain/repositories/photo_repository.dart';
import 'package:kairotasks/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/test_database.dart';

class MockFunctionsClient extends Mock implements FunctionsClient {}

class MockPhotoRepository extends Mock implements PhotoRepository {}

void main() {
  late MockSupabaseClient client;
  late MockFunctionsClient functions;
  late MockPhotoRepository photos;
  late AppDatabase db;
  late ProfileRepositoryImpl repository;

  setUpAll(() => registerFallbackValue(HttpMethod.post));

  setUp(() {
    client = MockSupabaseClient();
    functions = MockFunctionsClient();
    photos = MockPhotoRepository();
    db = testDatabase();
    when(() => client.functions).thenReturn(functions);
    when(
      () => functions.invoke(any(), method: any(named: 'method')),
    ).thenAnswer((_) async => const FunctionResponse(status: 200));
    when(() => photos.forgetLocal(any())).thenAnswer((_) async {});
    repository = ProfileRepositoryImpl(
      client,
      FakeCurrentUser(),
      db,
      photos,
      JsonCache(db),
    );
  });

  tearDown(() => db.close());

  Future<int> rowsOf(String userId) async {
    var total = 0;
    for (final table in db.allTables) {
      final userCol = table.$columns.where((c) => c.name == 'user_id');
      if (userCol.isEmpty) continue;
      final count = await db
          .customSelect(
            'SELECT COUNT(*) AS c FROM ${table.actualTableName} '
            'WHERE user_id = ?',
            variables: [Variable.withString(userId)],
          )
          .getSingle();
      total += count.read<int>('c');
    }
    return total;
  }

  Future<void> seed(String userId) async {
    await db.into(db.cachedGoals).insert(
      CachedGoalsCompanion.insert(
        userId: userId,
        id: 'g',
        position: 0,
        data: '{}',
      ),
    );
    await db.into(db.cachedTaskPhotos).insert(
      CachedTaskPhotosCompanion.insert(userId: userId, taskId: 't', data: '{}'),
    );
    await JsonCache(db).write(userId, 'profile', {'id': userId});
  }

  test('deleting the account leaves nothing of it on the device', () async {
    await seed('me');
    await seed('other');

    final result = await repository.deleteAccount();

    expect(result.isRight(), isTrue);
    verify(
      () => functions.invoke('delete-account', method: HttpMethod.post),
    ).called(1);
    verify(() => photos.forgetLocal('me')).called(1);
    expect(await rowsOf('me'), 0);
    expect(await rowsOf('other'), greaterThan(0));
  });

  test('nothing is cleared when the server refuses', () async {
    await seed('me');
    when(
      () => functions.invoke(any(), method: any(named: 'method')),
    ).thenThrow(const FunctionException(status: 500));

    final result = await repository.deleteAccount();

    expect(result.isLeft(), isTrue);
    verifyNever(() => photos.forgetLocal(any()));
    expect(await rowsOf('me'), greaterThan(0));
  });
}
