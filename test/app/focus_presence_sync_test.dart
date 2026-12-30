import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/app/focus_presence_sync.dart';
import 'package:kairotasks/core/services/haptics_service.dart';
import 'package:kairotasks/core/services/preferences_service.dart';
import 'package:kairotasks/features/focus/domain/focus_session.dart';
import 'package:kairotasks/features/focus/presentation/cubit/focus_cubit.dart';
import 'package:kairotasks/features/social/domain/services/focus_presence.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockAlarm extends Mock implements FocusAlarm {}

class _MockPresence extends Mock implements FocusPresence {}

void main() {
  late _MockAlarm alarm;
  late _MockPresence presence;
  late PreferencesService prefs;
  late DateTime now;

  setUpAll(() {
    registerFallbackValue(Duration.zero);
    registerFallbackValue(DateTime(2026));
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    alarm = _MockAlarm();
    when(() => alarm.cancel()).thenAnswer((_) async {});
    when(
      () => alarm.schedule(
        after: any(named: 'after'),
        taskTitle: any(named: 'taskTitle'),
      ),
    ).thenAnswer((_) async {});
    presence = _MockPresence();
    when(() => presence.share(until: any(named: 'until')))
        .thenAnswer((_) async {});
    when(() => presence.stop()).thenAnswer((_) async {});
    prefs = PreferencesService(HapticsService());
    now = DateTime(2026, 12, 29, 10);
  });

  test('a running focus round is shared once, with its end', () {
    fakeAsync((async) {
      final focus = FocusCubit(alarm, clock: () => now);
      FocusPresenceSync(focus, presence, prefs).start();
      focus.choose(null);
      async
        ..flushMicrotasks()
        ..elapse(
          const Duration(seconds: 5),
        ); // ticks emit, nothing new to share
      verify(() => presence.share(until: now.add(FocusSession.focusLength)))
          .called(1);
      focus.close();
    });
  });

  test('pausing stops sharing; a rest is never shared', () {
    fakeAsync((async) {
      final focus = FocusCubit(alarm, clock: () => now);
      FocusPresenceSync(focus, presence, prefs).start();
      focus
        ..choose(null)
        ..toggle(); // pause
      async.flushMicrotasks();
      verify(() => presence.stop()).called(1);

      focus.next(); // the rest starts running
      async.flushMicrotasks();
      verifyNever(() => presence.share(until: now.add(FocusSession.shortRest)));
      focus.close();
    });
  });

  test('turning the Yo switch off stops sharing a running round', () {
    fakeAsync((async) {
      final focus = FocusCubit(alarm, clock: () => now);
      FocusPresenceSync(focus, presence, prefs).start();
      focus.choose(null);
      async.flushMicrotasks();
      prefs.setShowFocus(value: false);
      async.flushMicrotasks();
      verify(() => presence.stop()).called(1);
      focus.close();
    });
  });

  test('with the switch off nothing is shared', () {
    fakeAsync((async) {
      prefs.setShowFocus(value: false);
      final focus = FocusCubit(alarm, clock: () => now);
      FocusPresenceSync(focus, presence, prefs).start();
      focus.choose(null);
      async.flushMicrotasks();
      verifyNever(() => presence.share(until: any(named: 'until')));
      focus.close();
    });
  });
}
