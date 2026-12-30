import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/features/dashboard/domain/mascot/mascot_mood.dart';
import 'package:kairotasks/features/dashboard/presentation/widgets/mascot/mascot_behavior.dart';
import 'package:kairotasks/features/dashboard/presentation/widgets/mascot/mascot_pose.dart';

void main() {
  MascotBehaviorScheduler scheduler({int seed = 7}) =>
      MascotBehaviorScheduler(math.Random(seed), firstAt: 4);

  /// Runs the scheduler for [seconds] in 10 Hz steps and returns every
  /// behavior that started.
  List<MascotBehavior> run(
    MascotBehaviorScheduler s,
    MascotMood mood, {
    double seconds = 60,
  }) {
    final started = <MascotBehavior>[];
    ActiveBehavior? last;
    for (var t = 0.0; t <= seconds; t += 0.1) {
      s.update(t, mood);
      final active = s.active;
      if (active != null && !identical(active, last)) {
        started.add(active.behavior);
      }
      last = active;
    }
    return started;
  }

  group('scheduler', () {
    test('waits for the first slot, then does one thing at a time', () {
      final s = scheduler()..update(3.9, MascotMood.idle);
      expect(s.active, isNull);

      s.update(4, MascotMood.idle);
      final first = s.active!;
      s.update(first.start + first.behavior.duration / 2, MascotMood.idle);
      expect(identical(s.active, first), isTrue);

      s.update(first.end, MascotMood.idle);
      expect(s.active, isNull);
      expect(
        s.nextAt - first.end,
        inInclusiveRange(
          MascotBehaviorScheduler.minGap,
          MascotBehaviorScheduler.maxGap,
        ),
      );
    });

    test('a minute of idle life shows at least five different things', () {
      for (var seed = 0; seed < 50; seed++) {
        final started = run(scheduler(seed: seed), MascotMood.idle);
        expect(started.toSet().length, greaterThanOrEqualTo(5));
      }
    });

    test('nothing repeats among the last few', () {
      final started = run(scheduler(), MascotMood.idle, seconds: 1200);
      for (var i = 4; i < started.length; i++) {
        expect(started.sublist(i - 4, i), isNot(contains(started[i])));
      }
    });

    test('the belly is rarer than a look', () {
      final started = run(scheduler(), MascotMood.idle, seconds: 6000);
      int count(MascotBehavior b) => started.where((s) => s == b).length;
      expect(count(MascotBehavior.belly), greaterThan(0));
      expect(
        count(MascotBehavior.belly) * 2,
        lessThan(count(MascotBehavior.look)),
      );
    });

    test('while focused only an ear or the eyes move', () {
      expect(run(scheduler(), MascotMood.focused, seconds: 600).toSet(), {
        MascotBehavior.ear,
        MascotBehavior.slowBlink,
      });
    });

    test('trigger starts right away and cancel ends it', () {
      final s = scheduler()..trigger(MascotBehavior.yawn, 1);
      expect(s.active?.behavior, MascotBehavior.yawn);
      s.cancel(1.2);
      expect(s.active, isNull);
    });
  });

  group('timelines', () {
    for (final behavior in MascotBehavior.values) {
      for (final mood in MascotMood.values) {
        test('${behavior.name} from ${mood.name} has no jump', () {
          final base = MascotPose.forMood(mood);
          for (final edge in [0.0, 1.0]) {
            final pose = behavior.poseAt(edge, base);
            for (final part in MascotPart.values) {
              expect(
                pose[part],
                closeTo(base[part], 1e-6),
                reason: '${part.name} at $edge',
              );
            }
          }
          // The target itself moves smoothly at 60 frames a second; the
          // springs then soften it more.
          final frames = (behavior.duration * 60).ceil();
          var before = base;
          for (var f = 1; f <= frames; f++) {
            final now = behavior.poseAt(f / frames, base);
            for (final part in MascotPart.values) {
              final distance = _isDistance(part);
              expect(
                (now[part] - before[part]).abs(),
                lessThan(distance ? 9 : 0.35),
                reason: '${part.name} at frame $f of $frames',
              );
            }
            before = now;
          }
        });
      }
    }
  });
}

bool _isDistance(MascotPart part) =>
    part.index >= MascotPart.body0X.index ||
    const {
      MascotPart.shiftX,
      MascotPart.headX,
      MascotPart.headY,
      MascotPart.pawLeftX,
      MascotPart.pawLeftY,
      MascotPart.pawRightX,
      MascotPart.pawRightY,
      MascotPart.hindX,
    }.contains(part);
