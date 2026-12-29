import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/features/social/domain/services/focus_presence.dart';
import 'package:kairotasks/features/social/presentation/cubit/friends_focus_cubit.dart';
import 'package:mocktail/mocktail.dart';

class _MockPresence extends Mock implements FocusPresence {}

void main() {
  late _MockPresence presence;
  late StreamController<Map<String, DateTime>> updates;
  late DateTime now;

  setUp(() {
    presence = _MockPresence();
    updates = StreamController<Map<String, DateTime>>.broadcast();
    when(() => presence.watch(any())).thenAnswer((_) => updates.stream);
    now = DateTime(2026, 12, 29, 10);
  });

  test('shows minutes left, rounded up, and drops ended rounds', () {
    fakeAsync((async) {
      final cubit = FriendsFocusCubit(presence, clock: () => now)
        ..watch(['ana', 'leo']);
      updates.add({'ana': now.add(const Duration(minutes: 12, seconds: 10))});
      async.flushMicrotasks();
      expect(cubit.state.focusing, {'ana': 13});
      expect(cubit.state.minutesLeft('leo'), isNull);

      now = now.add(const Duration(minutes: 13));
      async.elapse(const Duration(seconds: 30));
      expect(cubit.state.focusing, isEmpty);
      cubit.close();
    });
  });

  test('watching the same friends again does not resubscribe', () {
    final cubit = FriendsFocusCubit(presence, clock: () => now)
      ..watch(['leo', 'ana'])
      ..watch(['ana', 'leo']);
    verify(() => presence.watch(['ana', 'leo'])).called(1);
    cubit.close();
  });

  test('no friends: nothing is watched', () {
    final cubit = FriendsFocusCubit(presence, clock: () => now)..watch([]);
    verifyNever(() => presence.watch(any()));
    expect(cubit.state.focusing, isEmpty);
    cubit.close();
  });

  test('stream errors leave the list as it is', () {
    fakeAsync((async) {
      final cubit = FriendsFocusCubit(presence, clock: () => now)
        ..watch(['ana']);
      updates.addError(Exception('socket'));
      async.flushMicrotasks();
      expect(cubit.state.focusing, isEmpty);
      cubit.close();
    });
  });
}
