import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/errors/exceptions.dart';
import 'package:kairotasks/core/errors/failures.dart';
import 'package:kairotasks/core/network/guard_remote.dart';
import 'package:kairotasks/core/network/reachability.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  setUp(Reachability.instance.reset);

  Future<void> fails(Object error) => guardRemote<void>(() async {
    // Each case throws what Supabase or the platform would.
    // ignore: only_throw_errors
    throw error;
  });

  test('returns the value and marks the server reached', () async {
    Reachability.instance.reportUnreachable();
    expect(await guardRemote(() async => 3), 3);
    expect(Reachability.instance.online, isTrue);
  });

  for (final (name, error) in [
    ('socket', const SocketException('down')),
    ('http client', Exception('Failed host lookup')),
    ('auth retryable fetch', AuthRetryableFetchException()),
    ('timeout', TimeoutException('slow')),
  ]) {
    test('$name errors are network errors and mark offline', () async {
      await expectLater(fails(error), throwsA(isA<NetworkException>()));
      expect(Reachability.instance.online, isFalse);
    });
  }

  test(
    'a server answer is a server error and the server was reached',
    () async {
      await expectLater(
        fails(const PostgrestException(message: 'nope', code: '23505')),
        throwsA(isA<ServerException>().having((e) => e.code, 'code', '23505')),
      );
      expect(Reachability.instance.online, isTrue);
    },
  );

  test('a domain failure passes through untouched', () async {
    await expectLater(
      fails(const UsernameTakenFailure()),
      throwsA(isA<UsernameTakenFailure>()),
    );
  });

  test('a slow call times out as a network error', () async {
    await expectLater(
      guardRemote(
        () => Completer<void>().future,
        timeout: const Duration(milliseconds: 10),
      ),
      throwsA(isA<NetworkException>()),
    );
  });

  test('a new connection clears a failed request', () {
    Reachability.instance
      ..reportUnreachable()
      ..setConnected(value: false)
      ..setConnected(value: true);
    expect(Reachability.instance.online, isTrue);
  });
}
