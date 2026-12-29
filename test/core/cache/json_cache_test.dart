import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/cache/json_cache.dart';
import 'package:kairotasks/core/database/app_database.dart';
import 'package:kairotasks/core/errors/exceptions.dart';
import 'package:kairotasks/core/errors/failures.dart';
import 'package:kairotasks/core/network/reachability.dart';

import '../../helpers/test_database.dart';

void main() {
  late AppDatabase db;
  late JsonCache cache;

  setUp(() {
    Reachability.instance.reset();
    db = testDatabase();
    cache = JsonCache(db);
  });

  tearDown(() => db.close());

  test('stores per user and clears one user only', () async {
    await cache.write('a', 'k', {'x': 1});
    await cache.write('b', 'k', [1, 2]);
    expect(await cache.read('a', 'k'), {'x': 1});
    await cache.clear('a');
    expect(await cache.read('a', 'k'), isNull);
    expect(await cache.read('b', 'k'), [1, 2]);
  });

  group('readThrough', () {
    Future<Object> run(Future<Object?> Function() fetch) async {
      final result = await cache.readThrough<int>(
        userId: 'a',
        key: 'n',
        fetch: fetch,
        build: (raw) => raw! as int,
      );
      return result.fold((f) => f, (v) => v);
    }

    test('returns fresh data and keeps a copy', () async {
      expect(await run(() async => 7), 7);
      expect(await cache.read('a', 'n'), 7);
    });

    test('falls back to the copy when the server is unreachable', () async {
      await cache.write('a', 'n', 5);
      expect(await run(() async => throw const NetworkException()), 5);
    });

    test('with no copy, offline is a NetworkFailure', () async {
      expect(
        await run(() async => throw const NetworkException()),
        isA<NetworkFailure>(),
      );
    });

    test('a server error is not hidden by the copy', () async {
      await cache.write('a', 'n', 5);
      expect(
        await run(() async => throw const ServerException()),
        isA<ServerFailure>(),
      );
    });

    test('while offline the copy comes back without waiting', () async {
      await cache.write('a', 'n', 5);
      Reachability.instance.reportUnreachable();
      var fetched = false;
      expect(
        await run(() async {
          fetched = true;
          return 9;
        }),
        5,
      );
      // The refresh still runs in the background and updates the copy.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(fetched, isTrue);
      expect(await cache.read('a', 'n'), 9);
    });
  });
}
