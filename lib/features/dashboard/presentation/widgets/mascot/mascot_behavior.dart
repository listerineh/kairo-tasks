import 'dart:math' as math;

import '../../../domain/mascot/mascot_mood.dart';
import 'mascot_pose.dart';

/// The cat things Kairo does on his own (docs/engineering/design-system.md §
/// Kairo, the cat). Each is a timeline ([poseAt]) that starts and ends on
/// the pose it was called from.
enum MascotBehavior {
  /// Stands up on all fours and looks around.
  stand(3.2),

  /// Front down, back up, eyes squeezed.
  stretch(3),

  /// Raises a paw to his mouth and licks it.
  groom(3.2),

  /// Opens wide, eyes shut, ears back.
  yawn(2.3),

  /// Turns his head to one side.
  look(2.4),

  /// A quick tail flick.
  flick(1.4),

  /// Presses with his front paws, one and then the other.
  knead(3.4),

  /// Scratches behind his ear.
  scratch(2.6),

  /// Notices the tip of his tail and tries to catch it.
  chaseTail(3.6),

  /// Tucks his paws in for a while.
  loaf(6),

  /// Rolls over and shows his belly.
  belly(4.6),

  /// One ear turns to a sound.
  ear(0.7),

  /// The slow blink cats give to people they trust.
  slowBlink(2.2),

  /// A long breath out.
  sigh(2.6),

  /// Glances up at you without moving.
  peek(2.4);

  const MascotBehavior(this.duration);

  /// Seconds the behavior lasts.
  final double duration;

  /// [base] at [t] (0..1) of this behavior. [side] is -1 left or 1 right,
  /// for the ones that pick a side.
  MascotPose poseAt(double t, MascotPose base, {double side = 1}) {
    final k = t.clamp(0.0, 1.0);
    return base.edit((d) => _play(d, k, side));
  }

  void _play(MascotDraft d, double t, double side) {
    switch (this) {
      case stand:
        final h = _hold(t, 0.25, 0.75);
        d.blend(MascotPose.forPosture(MascotPosture.standing), h);
        final look = math.sin(t * 2 * math.pi) * h;
        d[MascotPart.turn] += look * 0.8;
        d[MascotPart.lookX] += look;
      case stretch:
        final h = _hold(t, 0.3, 0.72);
        d.blend(MascotPose.forPosture(MascotPosture.stretching), h);
        // The last bit of the stretch trembles.
        d[MascotPart.lean] += 0.06 * math.sin(t * 60) * _bump(t) * h;
      case groom:
        final h = _hold(t, 0.18, 0.82);
        final lick = math.sin(t * 8 * math.pi) * h;
        d
          ..toward(MascotPart.pawRightX, d[MascotPart.headX] + 9, h)
          ..toward(MascotPart.pawRightY, d[MascotPart.headY] + 26 + 4 * lick, h)
          ..toward(MascotPart.eyeOpen, 0, 0.9 * h);
        d[MascotPart.tilt] += 0.16 * h + 0.03 * lick;
        d[MascotPart.eyeBend] -= 0.4 * h;
        d[MascotPart.mouthOpen] += h * (0.12 + 0.06 * lick);
      case yawn:
        final h = _hold(t, 0.35, 0.68);
        d.toward(MascotPart.eyeOpen, 0, h);
        d[MascotPart.mouthOpen] += 1.2 * h;
        d[MascotPart.eyeBend] -= 0.5 * h;
        d[MascotPart.pitch] -= 1.1 * h;
        d[MascotPart.earsFlat] += 0.35 * h;
        d[MascotPart.squash] -= 0.05 * h;
        d[MascotPart.whiskers] -= 0.8 * h;
      case look:
        final h = _hold(t, 0.2, 0.8);
        d[MascotPart.turn] += side * 0.95 * h;
        d[MascotPart.lookX] += side * h;
        d[MascotPart.tilt] += side * 0.05 * h;
        d[MascotPart.pupil] += 0.25 * h;
      case flick:
        final wave = math.sin(t * 6 * math.pi) * _bump(t);
        for (var i = 1; i < MascotPart.tailPoints; i++) {
          d.values[MascotPart.tail(i)] += wave * i * 5;
        }
      case knead:
        final h = _hold(t, 0.12, 0.88);
        final press = math.sin(t * 8 * math.pi) * h;
        d.toward(MascotPart.eyeOpen, 0, 0.75 * h);
        d[MascotPart.pawLeftY] -= 14 * math.max(0, press);
        d[MascotPart.pawRightY] -= 14 * math.max(0, -press);
        d[MascotPart.tilt] += 0.06 * press;
        d[MascotPart.lean] += 0.14 * press;
        d[MascotPart.mouth] += 0.4 * h;
      case scratch:
        final h = _hold(t, 0.2, 0.8);
        final rub = math.sin(t * 22 * math.pi) * h;
        d
          ..toward(MascotPart.pawRightX, d[MascotPart.headX] + 57, h)
          ..toward(MascotPart.pawRightY, d[MascotPart.headY] - 6 + 7 * rub, h)
          ..toward(MascotPart.eyeOpen, 0.12, h);
        d[MascotPart.tilt] += (0.3 + 0.02 * rub) * h;
        d[MascotPart.earRight] -= (0.5 + 0.25 * rub) * h;
        d[MascotPart.mouth] += 0.4 * h;
        d[MascotPart.lean] -= 0.1 * h;
      case chaseTail:
        final h = _hold(t, 0.2, 0.85);
        final tip = math.sin(t * 6 * math.pi) * h;
        final worried = MascotPose.forMood(MascotMood.worried);
        for (var i = MascotPart.tail(0); i <= MascotPart.tail(4) + 1; i++) {
          d.values[i] += (worried.values[i] - d.values[i]) * h;
        }
        d.values[MascotPart.tail(4)] += 9 * tip;
        d.values[MascotPart.tail(4) + 1] -= 9 * h * (1 - tip.abs());
        d
          ..toward(MascotPart.tailFront, 1, h)
          ..toward(MascotPart.pupil, 1, h);
        d[MascotPart.lookX] += -0.7 * h + 0.5 * tip;
        d[MascotPart.lookY] += h;
        d[MascotPart.pitch] += 0.9 * h;
        d[MascotPart.turn] += -0.35 * h + 0.3 * tip;
        d[MascotPart.headY] += 7 * h;
        // Pats at it whenever it stops.
        d[MascotPart.pawLeftX] -= 8 * h;
        d[MascotPart.pawLeftY] -= 20 * h * math.max(0, tip);
      case loaf:
        d.blend(MascotPose.forPosture(MascotPosture.loaf), _hold(t, .12, .88));
      case belly:
        final h = _hold(t, 0.22, 0.78);
        d.blend(MascotPose.forPosture(MascotPosture.belly), h);
        final wiggle = math.sin(t * 7 * math.pi) * h;
        d[MascotPart.pawLeftY] += 5 * wiggle;
        d[MascotPart.pawRightY] -= 5 * wiggle;
        d[MascotPart.tilt] += 0.05 * wiggle;
      case ear:
        final wave = math.sin(t * 4 * math.pi) * 0.8 * (1 - t);
        d[side > 0 ? MascotPart.earRight : MascotPart.earLeft] -= wave;
      case slowBlink:
        final h = _hold(t, 0.35, 0.6);
        d.toward(MascotPart.eyeOpen, 0, h);
        d[MascotPart.eyeBend] -= 0.4 * h;
        d[MascotPart.mouth] += 0.3 * h;
        d[MascotPart.pitch] -= 0.3 * h;
      case sigh:
        final breath = _bump(t);
        d.toward(MascotPart.eyeOpen, 0, 0.5 * _hold(t, 0.4, 0.7));
        d[MascotPart.squash] -= 0.06 * breath;
        d[MascotPart.headY] -= 2 * breath;
      case peek:
        final h = _hold(t, 0.2, 0.8);
        d[MascotPart.turn] += side * 0.5 * h;
        d[MascotPart.lookX] += side * 0.9 * h;
        d[MascotPart.lookY] -= 0.5 * h;
    }
  }
}

/// 0 → 1 → 0, eased.
double _bump(double t) => math.sin(t * math.pi);

double _ease(double t) => t * t * (3 - 2 * t);

/// Eases in until [a], stays at 1 and eases out from [b].
double _hold(double t, double a, double b) {
  if (t < a) return _ease(t / a);
  if (t > b) return _ease((1 - t) / (1 - b));
  return 1;
}

/// One running behavior.
class ActiveBehavior {
  const ActiveBehavior(this.behavior, this.start, {this.side = 1});

  final MascotBehavior behavior;

  /// Controller time (seconds) when it started.
  final double start;

  /// -1 left or 1 right.
  final double side;

  double get end => start + behavior.duration;

  MascotPose poseAt(double time, MascotPose base) =>
      behavior.poseAt((time - start) / behavior.duration, base, side: side);
}

/// Decides when Kairo does a cat thing.
///
/// Pure: time comes in as seconds and randomness from an injected
/// `math.Random`, so tests run it with a fake clock and a fixed seed. Each
/// mood has its own things with a weight (the big ones are rare), and none
/// of the last few repeats. [trigger] starts one right away (a tap, his
/// page).
class MascotBehaviorScheduler {
  MascotBehaviorScheduler(this._random, {double firstAt = minGap})
    : _nextAt = firstAt;

  /// Calm between two things, in seconds.
  static const double minGap = 2.5;
  static const double maxGap = 5.5;

  static const _repertoire = <MascotMood, Map<MascotBehavior, double>>{
    MascotMood.idle: {
      MascotBehavior.look: 3,
      MascotBehavior.ear: 3,
      MascotBehavior.flick: 2,
      MascotBehavior.slowBlink: 2,
      MascotBehavior.knead: 1.4,
      MascotBehavior.groom: 1.4,
      MascotBehavior.yawn: 1,
      MascotBehavior.stand: 0.8,
      MascotBehavior.stretch: 0.8,
      MascotBehavior.scratch: 0.8,
      MascotBehavior.loaf: 0.6,
      MascotBehavior.chaseTail: 0.4,
      MascotBehavior.belly: 0.3,
    },
    MascotMood.happy: {
      MascotBehavior.knead: 3,
      MascotBehavior.ear: 2,
      MascotBehavior.flick: 2,
      MascotBehavior.look: 1,
      MascotBehavior.belly: 0.8,
      MascotBehavior.chaseTail: 0.5,
    },
    MascotMood.focused: {MascotBehavior.ear: 2, MascotBehavior.slowBlink: 1},
    MascotMood.worried: {MascotBehavior.peek: 3, MascotBehavior.ear: 2},
    MascotMood.sad: {MascotBehavior.sigh: 2, MascotBehavior.peek: 2},
    MascotMood.sleeping: {MascotBehavior.ear: 1},
  };

  /// How many of the last things may not come back yet.
  static const _memory = 4;

  final math.Random _random;
  final List<MascotBehavior> _recent = [];
  double _nextAt;
  ActiveBehavior? _active;

  ActiveBehavior? get active => _active;

  /// Time at which the next spontaneous behavior may start.
  double get nextAt => _nextAt;

  /// Ends a finished behavior and maybe starts the next one.
  void update(double time, MascotMood mood) {
    final active = _active;
    if (active != null && time >= active.end) {
      _active = null;
      _scheduleAfter(time);
    }
    if (_active == null && time >= _nextAt) _start(_pick(mood), time);
  }

  /// Starts [behavior] now, replacing any running one.
  void trigger(MascotBehavior behavior, double time) => _start(behavior, time);

  /// Stops the current behavior (a hop, a new mood) and waits a little.
  void cancel(double time) {
    _active = null;
    _scheduleAfter(time);
  }

  MascotBehavior _pick(MascotMood mood) {
    final options = _repertoire[mood]!;
    final keep = math.min(_memory, options.length - 1);
    final recent = _recent.reversed.take(keep).toSet();
    final fresh = options.entries.where((e) => !recent.contains(e.key));
    var roll =
        _random.nextDouble() * fresh.fold(0.0, (sum, e) => sum + e.value);
    for (final MapEntry(:key, :value) in fresh) {
      roll -= value;
      if (roll <= 0) return key;
    }
    return fresh.last.key;
  }

  void _start(MascotBehavior behavior, double time) {
    _recent.add(behavior);
    if (_recent.length > _memory) _recent.removeAt(0);
    _active = ActiveBehavior(behavior, time, side: _random.nextBool() ? 1 : -1);
  }

  void _scheduleAfter(double time) {
    _nextAt = time + minGap + _random.nextDouble() * (maxGap - minGap);
  }
}
