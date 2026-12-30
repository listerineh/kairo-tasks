import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../../../domain/mascot/mascot_mood.dart';
import 'mascot_behavior.dart';
import 'mascot_pose.dart';
import 'mascot_transition.dart';

/// Brings [MascotPose] to life. Every value has its own spring toward a
/// target made of the mood, the running [MascotBehavior], where he looks,
/// the hand petting him and the jump in progress.
///
/// The body is heavy and the face quick, and fur and belly trail behind
/// every move ([lag]). Breathing, the tail sway and blinks are added when
/// the pose is read. With [reduced] motion nothing moves: each mood is one
/// still pose.
class MascotController extends ChangeNotifier {
  MascotController({
    required TickerProvider vsync,
    MascotMood mood = MascotMood.idle,
    bool reduceMotion = false,
    math.Random? random,
  }) : _mood = mood,
       _from = mood,
       _reduced = reduceMotion,
       _random = random ?? math.Random() {
    _behaviors = MascotBehaviorScheduler(
      _random,
      firstAt: 1.5 + _random.nextDouble() * 2.5,
    );
    _snap();
    _scheduleBlink();
    _ticker = vsync.createTicker(_onTick);
    _syncTicker();
  }

  // His own springs: slower than the interface, because he has weight.
  static final _heavy = _spring(74, 0.82);
  static final _quick = _spring(210, 0.82);
  static final _jelly = _spring(260, 0.34);

  static SpringDescription _spring(double stiffness, double ratio) =>
      SpringDescription.withDampingRatio(
        mass: 1,
        stiffness: stiffness,
        ratio: ratio,
      );

  static const _quickParts = {
    MascotPart.eyeOpen,
    MascotPart.lowerLid,
    MascotPart.eyeBend,
    MascotPart.lookX,
    MascotPart.lookY,
    MascotPart.earLeft,
    MascotPart.earRight,
    MascotPart.pupil,
    MascotPart.pawLeftX,
    MascotPart.pawLeftY,
    MascotPart.pawRightX,
    MascotPart.pawRightY,
    MascotPart.mouthOpen,
    MascotPart.tailFront,
  };

  static final List<SpringDescription> _springs = [
    for (final part in MascotPart.values)
      if (part == MascotPart.squash)
        _jelly
      else if (_quickParts.contains(part))
        _quick
      else
        _heavy,
  ];

  static const _purrFor = 1.8;

  /// Seconds to get up before doing something he was asked for.
  static const _getUp = 0.6;

  final math.Random _random;
  late final MascotBehaviorScheduler _behaviors;
  late final Ticker _ticker;
  late MascotDraft _x;
  late List<double> _v;

  MascotMood _mood;
  MascotMood _from;
  double _moodAt = double.negativeInfinity;
  bool _reduced;

  /// Up for a moment to do something, though his mood has him lying down.
  bool _gotUp = false;
  Duration _lastTick = Duration.zero;
  double _time = 0;

  double _blinkAt = 0;
  double? _blinkStart;
  Offset _look = Offset.zero;
  bool _touching = false;
  double _purrUntil = -1;
  double _pet = 0;
  Offset _lag = Offset.zero;
  Offset _lagVelocity = Offset.zero;
  _Jump? _jump;

  MascotMood get mood => _mood;
  MascotMood get _bodyMood => _gotUp ? MascotMood.idle : _mood;
  bool get reduced => _reduced;

  /// The cat thing running now, if any.
  MascotBehavior? get behavior => _behaviors.active?.behavior;

  bool get isJumping => _jump != null;

  /// Whether a hand (or a run of taps) has him purring.
  bool get isPurring => _touching || _time < _purrUntil;

  /// How far fur and belly trail behind the current move.
  Offset get lag => _reduced ? Offset.zero : _lag;

  /// The pose to paint now, with breathing, the tail sway and blinks.
  MascotPose get pose {
    if (_reduced) return _x.build();
    final d = MascotDraft(List.of(_x.values));
    _breathe(d);
    _swayTail(d);
    d[MascotPart.eyeOpen] *= _lids;
    if (_pet > 0.3) {
      // The purr itself: a tremble too small to read as a move.
      d[MascotPart.headX] += math.sin(_time * 150) * 0.35;
      d[MascotPart.shiftX] += math.sin(_time * 141) * 0.25;
    }
    return d.build();
  }

  set reduced(bool value) {
    if (value == _reduced) return;
    _reduced = value;
    if (value) _snap();
    _syncTicker();
    notifyListeners();
  }

  void setMood(MascotMood mood) {
    if (mood == _mood) return;
    _from = _bodyMood;
    _mood = mood;
    _moodAt = _time;
    _gotUp = false;
    _behaviors.cancel(_time);
    if (_reduced) _snap();
    notifyListeners();
  }

  /// Where he looks, -1..1 on each axis (a finger, the scroll).
  void look(double x, double y) {
    _look = Offset(x.clamp(-1, 1), y.clamp(-1, 1));
  }

  /// A hand on him ([touching]) or gone. He leans into it and purrs.
  void pet({required bool touching}) {
    if (_reduced) return;
    _touching = touching;
    if (touching) _behaviors.cancel(_time);
  }

  /// Several taps in a row: he purrs for a moment.
  void purr() {
    if (_reduced) return;
    _purrUntil = _time + _purrFor;
    _behaviors.cancel(_time);
  }

  /// A task was completed: he crouches, hops and lands with his weight.
  /// [big] is for the last one of the day and other wins: a somersault.
  void hop({bool big = false}) {
    if (_reduced || (_jump != null && !_jump!.landed)) return;
    _behaviors.cancel(_time);
    _x[MascotPart.spin] = 0;
    _jump = _Jump(big: big);
  }

  /// The cat was tapped: an ear twitch and a small cat thing.
  void poke() {
    if (_reduced) return;
    final ear = _random.nextBool() ? MascotPart.earLeft : MascotPart.earRight;
    _v[ear.index] -= 9;
    const answers = [
      MascotBehavior.look,
      MascotBehavior.slowBlink,
      MascotBehavior.flick,
      MascotBehavior.yawn,
      MascotBehavior.groom,
    ];
    if (_mood.isLying) return;
    perform(answers[_random.nextInt(answers.length)]);
  }

  /// Starts [behavior] now (taps, his page). Ignored under reduced motion.
  void perform(MascotBehavior behavior) {
    if (_reduced) return;
    var start = _time;
    if (_bodyMood.isLying) {
      // He gets up first, does it and lies down again.
      _from = _mood;
      _moodAt = _time;
      _gotUp = true;
      start += _getUp;
    }
    _behaviors.trigger(behavior, start);
    notifyListeners();
  }

  /// Steps the physics by [dt] seconds. Called by the ticker; exposed so
  /// tests can drive time without frames.
  @visibleForTesting
  void advance(double dt) {
    if (_reduced || dt <= 0) return;
    _time += dt;
    _pet += ((isPurring ? 1 : 0) - _pet) * math.min(1, dt * 7);
    if (_jump == null && !isPurring) _behaviors.update(_time, _mood);
    if (_gotUp && _behaviors.active == null) {
      _from = MascotMood.idle;
      _moodAt = _time;
      _gotUp = false;
    }

    final before = _headPosition;
    final target = _compose().values;
    _stepJump(dt);
    final steps = (dt / (1 / 120)).ceil();
    final h = dt / steps;
    for (var i = 0; i < target.length; i++) {
      // The jump owns these two.
      if (i == MascotPart.lift.index || i == MascotPart.spin.index) continue;
      final spring = _springs[i];
      for (var s = 0; s < steps; s++) {
        _v[i] +=
            ((target[i] - _x.values[i]) * spring.stiffness -
                _v[i] * spring.damping) *
            h;
        _x.values[i] += _v[i] * h;
      }
    }
    _trail(before, dt, steps);
    if (_time >= _blinkAt) {
      _blinkStart = _time;
      _scheduleBlink();
    }
    notifyListeners();
  }

  MascotPose _compose() {
    var pose = MascotTransition.target(_from, _bodyMood, _time - _moodAt);
    final active = _behaviors.active;
    if (active != null) pose = active.poseAt(_time, pose);
    return pose.edit((d) {
      if (_bodyMood != MascotMood.sleeping) {
        d[MascotPart.turn] += _look.dx * 0.7;
        d[MascotPart.lookX] += _look.dx * 0.9;
        d[MascotPart.lookY] += _look.dy * 0.8;
        d[MascotPart.pitch] += _look.dy * 0.5;
        if (_look != Offset.zero) d[MascotPart.pupil] += 0.25;
      }
      if (_pet > 0.02) {
        d
          ..toward(MascotPart.eyeOpen, 0, _pet)
          ..toward(MascotPart.eyeBend, 0.75, _pet)
          ..toward(MascotPart.eyeSad, 0, _pet)
          ..toward(MascotPart.mouth, 0.9, _pet)
          ..toward(MascotPart.earsFlat, 0.2, _pet);
        d[MascotPart.blush] += 0.8 * _pet;
        d[MascotPart.tilt] += _look.dx * 0.16 * _pet;
        d[MascotPart.pitch] -= 0.3 * _pet;
      }
      _jump?.shape(d);
    });
  }

  void _stepJump(double dt) {
    final jump = _jump;
    if (jump == null) return;
    jump.step(dt, _x, _v);
    if (jump.finished) _jump = null;
  }

  Offset get _headPosition => Offset(
    _x[MascotPart.headX] +
        _x[MascotPart.lean] * 30 +
        _x[MascotPart.turn] * 6 +
        _x[MascotPart.shiftX],
    _x[MascotPart.headY] - _x[MascotPart.lift],
  );

  /// Fur and belly swing on a loose spring pulled back by his speed.
  void _trail(Offset before, double dt, int steps) {
    final speed = (_headPosition - before) / dt;
    final pull = Offset(
      (-speed.dx * 0.05).clamp(-6, 6),
      (-speed.dy * 0.05).clamp(-6, 6),
    );
    final h = dt / steps;
    for (var s = 0; s < steps; s++) {
      _lagVelocity += ((pull - _lag) * 170 - _lagVelocity * 9) * h;
      _lag += _lagVelocity * h;
    }
  }

  /// Belly and chest move, not the whole drawing.
  void _breathe(MascotDraft d) {
    final (period, depth) = switch (_bodyMood) {
      MascotMood.sleeping => (5.2, 2.4),
      MascotMood.worried => (2.4, 1.4),
      _ => (3.8, 1.4),
    };
    final breath = math.sin(_time / period * 2 * math.pi) * depth;
    for (final i in const [2, 3, 4]) {
      d.values[MascotPart.body(i)] += breath;
    }
    for (final i in const [8, 9, 10]) {
      d.values[MascotPart.body(i)] -= breath;
    }
    for (final i in const [0, 1, 11]) {
      d.values[MascotPart.body(i) + 1] -= breath * 0.8;
    }
    d[MascotPart.headY] -= breath * 0.6;
  }

  /// A lazy sway that grows toward the tip; wrapped around him, only the
  /// tip taps now and then.
  void _swayTail(MascotDraft d) {
    final free = 1 - d[MascotPart.tailFront].clamp(0.0, 1.0);
    for (var i = 1; i < MascotPart.tailPoints; i++) {
      final wave = math.sin(_time * 1.5 - i * 0.7) * i * 1.7 * free;
      d.values[MascotPart.tail(i)] += wave;
      d.values[MascotPart.tail(i) + 1] += wave * 0.35;
    }
    d[MascotPart.tail4Y] += math.min(0, math.sin(_time * 2.1)) * 5 * (1 - free);
  }

  double get _lids {
    final start = _blinkStart;
    if (start == null) return 1;
    final t = (_time - start) / 0.17;
    return t >= 1 ? 1 : 1 - math.sin(t * math.pi);
  }

  void _scheduleBlink() {
    // Now and then, two in a row.
    final gap = _random.nextInt(5) == 0
        ? 0.32
        : 2.4 + _random.nextDouble() * 3.6;
    _blinkAt = _time + gap;
  }

  void _snap() {
    _x = MascotDraft.of(MascotPose.forMood(_mood));
    _v = List.filled(MascotPart.values.length, 0);
    _from = _mood;
    _gotUp = false;
    _jump = null;
    _lag = _lagVelocity = Offset.zero;
    _pet = 0;
    _touching = false;
    _purrUntil = -1;
    _blinkStart = null;
  }

  void _syncTicker() {
    if (!_reduced && !_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    } else if (_reduced && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    // Clamp long gaps (app resumed) so springs never explode.
    advance(dt.clamp(0, 1 / 20));
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// Crouch, flight and landing.
class _Jump {
  _Jump({required this.big});

  static const _gravity = 780.0;

  final bool big;
  double _phase = 0;
  double _speed = 0;
  bool _flying = false;
  bool landed = false;

  double get _crouch => big ? 0.26 : 0.16;
  bool get finished => landed && _phase > (big ? 1.1 : 0.6);

  void step(double dt, MascotDraft x, List<double> v) {
    _phase += dt;
    if (!_flying && !landed && _phase > _crouch) {
      _flying = true;
      _speed = big ? 235 : 150;
    } else if (_flying) {
      _speed -= _gravity * dt;
      x[MascotPart.lift] += _speed * dt;
      if (big) {
        final turned = (_phase - _crouch) / (2 * 235 / _gravity);
        x[MascotPart.spin] = _ease(turned.clamp(0.0, 1.0)) * 2 * math.pi;
      }
      if (x[MascotPart.lift] <= 0) {
        x[MascotPart.lift] = 0;
        x[MascotPart.spin] = 0;
        _flying = false;
        landed = true;
        _phase = 0;
        v[MascotPart.squash.index] = big ? 5 : 3.4;
      }
    }
  }

  static double _ease(double t) => t * t * (3 - 2 * t);

  /// What the jump asks of the rest of the cat.
  void shape(MascotDraft d) {
    d[MascotPart.blush] = 1;
    d[MascotPart.earsFlat] = 0;
    d[MascotPart.eyeSad] = 0;
    if (landed || big) {
      d[MascotPart.eyeOpen] = 0;
      d[MascotPart.eyeBend] = 1;
      d[MascotPart.mouth] = 1;
      d[MascotPart.mouthOpen] = 0.5;
    } else {
      d[MascotPart.eyeOpen] = 1.1;
    }
    if (_flying) {
      d[MascotPart.squash] = -0.08;
      d[MascotPart.pawLeftY] -= 16;
      d[MascotPart.pawRightY] -= 16;
      d[MascotPart.pawLeftX] -= 6;
      d[MascotPart.pawRightX] += 6;
      d[MascotPart.arms] = math.max(d[MascotPart.arms], 0.9);
    } else if (!landed) {
      d[MascotPart.squash] = big ? 0.24 : 0.17;
    }
  }
}
