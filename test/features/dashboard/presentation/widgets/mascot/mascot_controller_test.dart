import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/features/dashboard/domain/mascot/mascot_mood.dart';
import 'package:kairotasks/features/dashboard/presentation/widgets/mascot/mascot_behavior.dart';
import 'package:kairotasks/features/dashboard/presentation/widgets/mascot/mascot_controller.dart';
import 'package:kairotasks/features/dashboard/presentation/widgets/mascot/mascot_pose.dart';

void main() {
  MascotController controller({
    MascotMood mood = MascotMood.idle,
    bool reduced = false,
    int seed = 1,
  }) {
    final c = MascotController(
      vsync: const TestVSync(),
      mood: mood,
      reduceMotion: reduced,
      random: math.Random(seed),
    );
    addTearDown(c.dispose);
    return c;
  }

  /// Steps [seconds] in 60 Hz frames, calling [each] after every one.
  void run(MascotController c, double seconds, [void Function()? each]) {
    for (var t = 0.0; t < seconds; t += 1 / 60) {
      c.advance(1 / 60);
      each?.call();
    }
  }

  test('changes mood little by little and gets there', () {
    final c = controller()..setMood(MascotMood.happy);
    run(c, 0.1);
    expect(c.pose[MascotPart.mouth], inExclusiveRange(0.35, 1));
    run(c, 2);
    expect(c.pose[MascotPart.tail4Y], lessThan(-80));
    expect(c.pose[MascotPart.blush], greaterThan(0.9));
  });

  test('gathers himself low before lying down', () {
    final c = controller()..setMood(MascotMood.sad);
    var lowest = 0.0;
    run(c, 0.2, () => lowest = c.pose[MascotPart.headX]);
    // The head has not gone to the side yet.
    expect(lowest, greaterThan(-6));
    run(c, 2);
    expect(c.pose[MascotPart.headX], lessThan(-15));
  });

  test('no mood change jumps between two frames', () {
    for (final from in MascotMood.values) {
      for (final to in MascotMood.values) {
        final c = controller(mood: from)..setMood(to);
        var before = c.pose;
        run(c, 2, () {
          final now = c.pose;
          for (final part in [
            MascotPart.headX,
            MascotPart.headY,
            for (var i = 0; i < MascotPart.bodyPoints * 2; i++)
              MascotPart.values[MascotPart.body0X.index + i],
          ]) {
            expect(
              (now[part] - before[part]).abs(),
              lessThan(10),
              reason: '${from.name} to ${to.name}: ${part.name}',
            );
          }
          before = now;
        });
      }
    }
  });

  group('hop', () {
    test('crouches, flies and lands with a squash', () {
      final c = controller()..hop();
      run(c, 0.12);
      expect(c.pose[MascotPart.squash], greaterThan(0.05));
      expect(c.pose[MascotPart.lift], 0);

      var top = 0.0;
      var squash = 0.0;
      run(c, 1, () {
        top = math.max(top, c.pose[MascotPart.lift]);
        squash = math.max(squash, c.pose[MascotPart.squash]);
      });
      expect(top, greaterThan(10));
      expect(squash, greaterThan(0.08));
      run(c, 1);
      expect(c.pose[MascotPart.lift], 0);
      expect(c.isJumping, isFalse);
    });

    test('a big one turns all the way round and lands straight', () {
      final c = controller()..hop(big: true);
      var turned = 0.0;
      run(c, 3, () => turned = math.max(turned, c.pose[MascotPart.spin]));
      expect(turned, greaterThan(5.5));
      expect(c.pose[MascotPart.spin], 0);
      expect(c.pose[MascotPart.lift], 0);
    });

    test('interrupts the current behavior', () {
      final c = controller()..perform(MascotBehavior.groom);
      run(c, 0.5);
      c.hop();
      expect(c.behavior, isNull);
    });
  });

  test('fur and belly trail a move, then settle', () {
    final c = controller()..hop();
    var most = 0.0;
    run(c, 1, () => most = math.max(most, c.lag.distance));
    expect(most, greaterThan(2));
    c.setMood(MascotMood.focused);
    run(c, 3);
    expect(c.lag.distance, lessThan(1));
  });

  test('blinks every few seconds while awake', () {
    final c = controller(mood: MascotMood.worried);
    var least = 1.0;
    run(c, 8, () => least = math.min(least, c.pose[MascotPart.eyeOpen]));
    expect(least, lessThan(0.2));
  });

  test('looks at the finger', () {
    final c = controller(mood: MascotMood.worried)..look(1, 0);
    run(c, 1);
    expect(c.pose[MascotPart.lookX], greaterThan(0.6));
    expect(c.pose[MascotPart.turn], greaterThan(0.4));
  });

  test('petting closes his eyes and stops cat things until it ends', () {
    final c = controller()
      ..perform(MascotBehavior.stand)
      ..pet(touching: true);
    run(c, 10, () => expect(c.behavior, isNull));
    expect(c.isPurring, isTrue);
    expect(c.pose[MascotPart.eyeOpen], lessThan(0.05));

    c.pet(touching: false);
    run(c, 1);
    expect(c.isPurring, isFalse);
    expect(c.pose[MascotPart.eyeOpen], greaterThan(0.7));
  });

  test('a run of taps purrs only for a moment', () {
    final c = controller()..purr();
    run(c, 0.5);
    expect(c.isPurring, isTrue);
    run(c, 2);
    expect(c.isPurring, isFalse);
  });

  test('does something on his own within 10 s', () {
    final c = controller();
    final seen = <MascotBehavior>{};
    run(c, 10, () => seen.addAll([?c.behavior]));
    expect(seen, isNotEmpty);
  });

  test('a poke answers, but does not wake him', () {
    final awake = controller()..poke();
    expect(awake.behavior, isNotNull);
    final asleep = controller(mood: MascotMood.sleeping)..poke();
    expect(asleep.behavior, isNull);
  });

  test('asleep, he gets up to do what he is asked and lies down again', () {
    final c = controller(mood: MascotMood.sleeping)
      ..perform(MascotBehavior.knead);
    run(c, 2);
    expect(c.pose[MascotPart.headX], greaterThan(-6));
    run(c, 5);
    expect(c.behavior, isNull);
    expect(c.pose[MascotPart.headX], lessThan(-15));
    expect(c.pose[MascotPart.eyeOpen], lessThan(0.1));
  });

  group('reduced motion', () {
    test('every mood is one still pose', () {
      final c = controller(reduced: true);
      for (final mood in MascotMood.values) {
        c.setMood(mood);
        expect(c.pose, MascotPose.forMood(mood));
        expect(c.lag, Offset.zero);
      }
    });

    test('nothing moves him', () {
      final c = controller(reduced: true)
        ..hop(big: true)
        ..poke()
        ..purr()
        ..pet(touching: true)
        ..perform(MascotBehavior.stretch);
      run(c, 8);
      expect(c.pose, MascotPose.forMood(MascotMood.idle));
    });

    test('switching it on mid-move snaps to the mood', () {
      final c = controller()..setMood(MascotMood.happy);
      run(c, 0.1);
      c.reduced = true;
      expect(c.pose, MascotPose.forMood(MascotMood.happy));
    });
  });
}
