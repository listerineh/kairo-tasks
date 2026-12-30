import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../domain/mascot/mascot_mood.dart';

/// Every number that can move on the cat. Distances are in the painter's
/// 200-unit box, measured from the ground below him (x right, y down);
/// angles are radians.
enum MascotPart {
  /// Slides the whole cat sideways.
  shiftX,
  headX,
  headY,

  /// Head turn, -1 left .. 1 right (features slide across the face).
  turn,
  tilt,

  /// Head up (-1) or down (1).
  pitch,

  /// One ear at a time; negative swings it out.
  earLeft,
  earRight,

  /// 0 ears up .. 1 flat to the sides.
  earsFlat,

  /// 0 closed .. 1 open (a little over 1 when startled).
  eyeOpen,

  /// How round the lower lid is, 0..1.
  lowerLid,

  /// Curve of closed eyes: 1 happy arcs (^^) .. -1 asleep.
  eyeBend,

  /// Lifts the inner corners: a sad look.
  eyeSad,

  /// 0 a slit .. 1 wide.
  pupil,
  lookX,
  lookY,

  /// -1 frown .. 1 smile.
  mouth,
  mouthOpen,
  blush,

  /// Watery eyes.
  wet,
  pawLeftX,
  pawLeftY,
  pawRightX,
  pawRightY,

  /// Thickness of the front legs; 0 tucks them away.
  arms,
  paws,
  hindX,
  hindPaws,

  /// 0 tail behind the body .. 1 in front of it.
  tailFront,

  /// Vertical squash as a fraction of his height.
  squash,

  /// Height of a jump.
  lift,

  /// Somersault angle.
  spin,

  /// Weight shifted to one side.
  lean,
  whiskers,

  /// On his back: the shoulders and the hind feet show.
  rolled,

  /// Raised paws show their pads.
  palms,

  // The body outline (12 points clockwise from the neck) and the tail (5
  // points from its base).
  body0X,
  body0Y,
  body1X,
  body1Y,
  body2X,
  body2Y,
  body3X,
  body3Y,
  body4X,
  body4Y,
  body5X,
  body5Y,
  body6X,
  body6Y,
  body7X,
  body7Y,
  body8X,
  body8Y,
  body9X,
  body9Y,
  body10X,
  body10Y,
  body11X,
  body11Y,
  tail0X,
  tail0Y,
  tail1X,
  tail1Y,
  tail2X,
  tail2Y,
  tail3X,
  tail3Y,
  tail4X,
  tail4Y;

  static const bodyPoints = 12;
  static const tailPoints = 5;

  /// Index in [MascotPose.values] of the x of body point [i]; y follows.
  static int body(int i) => body0X.index + i * 2;

  /// Index in [MascotPose.values] of the x of tail point [i]; y follows.
  static int tail(int i) => tail0X.index + i * 2;
}

/// Body shapes a behavior or a reaction moves through, besides the moods.
enum MascotPosture {
  /// Up on all fours.
  standing,

  /// Front down, back up.
  stretching,

  /// Paws tucked in, eyes half shut.
  loaf,

  /// On his back, paws in the air.
  belly,

  /// One paw up to meet yours.
  highFive,

  /// Eyes shut, leaning in.
  purring,

  /// Eyes and mouth wide open.
  wow,
}

/// One frame of the cat. Every value is a plain number, so any pose blends
/// into any other and the controller can spring each one on its own.
@immutable
class MascotPose {
  MascotPose(List<double> values) : values = List.unmodifiable(values);

  /// Where the cat rests in [mood] (docs/engineering/design-system.md §
  /// Kairo, the cat).
  factory MascotPose.forMood(MascotMood mood) => _moods[mood]!;

  factory MascotPose.forPosture(MascotPosture posture) => _postures[posture]!;

  /// In [MascotPart] order.
  final List<double> values;

  double operator [](MascotPart part) => values[part.index];

  /// A copy changed by [change].
  MascotPose edit(void Function(MascotDraft draft) change) {
    final draft = MascotDraft.of(this);
    change(draft);
    return draft.build();
  }

  static final _moods = {
    for (final mood in MascotMood.values)
      mood: _bolita(switch (mood) {
        MascotMood.idle => const _Shape(_Body.sit, _Tail.out),
        MascotMood.happy => const _Shape(
          _Body.tall,
          _Tail.up,
          parts: {
            MascotPart.headY: -105,
            MascotPart.pitch: -0.5,
            MascotPart.eyeOpen: 0,
            MascotPart.eyeBend: 1,
            MascotPart.mouth: 1,
            MascotPart.mouthOpen: 0.4,
            MascotPart.blush: 1,
            MascotPart.whiskers: -0.3,
          },
        ),
        MascotMood.focused => const _Shape(
          _Body.loaf,
          _Tail.wrap,
          parts: {
            ..._tucked,
            MascotPart.pitch: 0.55,
            MascotPart.eyeOpen: 0.62,
            MascotPart.lookY: 0.75,
            MascotPart.pupil: 0.3,
            MascotPart.mouth: 0.05,
          },
        ),
        MascotMood.worried => const _Shape(
          _Body.low,
          _Tail.wrap,
          parts: {
            MascotPart.tailFront: 1,
            MascotPart.headY: -72,
            MascotPart.pitch: -0.35,
            MascotPart.earsFlat: 0.72,
            MascotPart.eyeOpen: 1.12,
            MascotPart.eyeSad: 0.2,
            MascotPart.pupil: 0.95,
            MascotPart.lookY: -0.25,
            MascotPart.mouth: -0.4,
            MascotPart.pawLeftX: -9,
            MascotPart.pawRightX: 9,
            MascotPart.hindPaws: 0.7,
            MascotPart.whiskers: 0.5,
            MascotPart.arms: 0.8,
          },
        ),
        MascotMood.sad => const _Shape(
          _Body.lie,
          _Tail.limp,
          parts: {
            MascotPart.tailFront: 1,
            MascotPart.shiftX: -8,
            MascotPart.headX: -20,
            MascotPart.headY: -33,
            MascotPart.tilt: -0.07,
            MascotPart.pitch: 0.2,
            MascotPart.earsFlat: 0.95,
            MascotPart.eyeOpen: 0.82,
            MascotPart.eyeSad: 0.34,
            MascotPart.pupil: 0.95,
            MascotPart.lookY: 0.25,
            MascotPart.mouth: -0.8,
            MascotPart.wet: 1,
            MascotPart.arms: 0,
            MascotPart.pawLeftX: -43,
            MascotPart.pawLeftY: 1,
            MascotPart.pawRightX: 3,
            MascotPart.pawRightY: 1,
            MascotPart.hindPaws: 0,
            MascotPart.whiskers: 0.8,
          },
          lying: true,
        ),
        MascotMood.sleeping => const _Shape(
          _Body.curl,
          _Tail.nose,
          parts: {
            MascotPart.tailFront: 1,
            MascotPart.headX: -24,
            MascotPart.headY: -31,
            MascotPart.tilt: -0.24,
            MascotPart.pitch: 0.4,
            MascotPart.earsFlat: 0.28,
            MascotPart.eyeOpen: 0,
            MascotPart.lowerLid: 0,
            MascotPart.eyeBend: -0.6,
            MascotPart.mouth: 0.4,
            MascotPart.arms: 0,
            MascotPart.paws: 0,
            MascotPart.hindPaws: 0,
            MascotPart.whiskers: 0.3,
          },
          lying: true,
        ),
      }),
  };

  static final _postures = {
    for (final posture in MascotPosture.values)
      posture: _bolita(switch (posture) {
        MascotPosture.standing => const _Shape(
          _Body.stand,
          _Tail.up,
          parts: {
            MascotPart.headY: -116,
            MascotPart.pitch: -0.2,
            MascotPart.pupil: 0.7,
            MascotPart.hindX: 27,
          },
        ),
        MascotPosture.stretching => const _Shape(
          _Body.stretch,
          _Tail.high,
          parts: {
            MascotPart.headX: -16,
            MascotPart.headY: -52,
            MascotPart.pitch: -0.6,
            MascotPart.tilt: -0.05,
            MascotPart.earsFlat: 0.4,
            MascotPart.eyeOpen: 0.04,
            MascotPart.eyeBend: 0.6,
            MascotPart.mouth: 0.7,
            MascotPart.pawLeftX: -42,
            MascotPart.pawLeftY: 5,
            MascotPart.pawRightX: 2,
            MascotPart.pawRightY: 5,
            MascotPart.hindX: 34,
          },
        ),
        MascotPosture.loaf => const _Shape(
          _Body.loaf,
          _Tail.wrap,
          parts: {
            ..._tucked,
            MascotPart.pitch: 0.2,
            MascotPart.eyeOpen: 0.3,
            MascotPart.eyeBend: 0.4,
            MascotPart.mouth: 0.5,
          },
        ),
        MascotPosture.belly => const _Shape(
          _Body.curl,
          _Tail.limp,
          parts: {
            MascotPart.headX: -40,
            MascotPart.headY: -29,
            MascotPart.tilt: -0.95,
            MascotPart.earsFlat: 0.3,
            MascotPart.pupil: 0.9,
            MascotPart.mouth: 0.9,
            MascotPart.mouthOpen: 0.25,
            MascotPart.blush: 0.6,
            MascotPart.pawLeftX: 14,
            MascotPart.pawLeftY: -66,
            MascotPart.pawRightX: 34,
            MascotPart.pawRightY: -70,
            MascotPart.hindPaws: 0,
            MascotPart.rolled: 1,
            MascotPart.palms: 1,
          },
          lying: true,
        ),
        MascotPosture.highFive => const _Shape(
          _Body.tall,
          _Tail.up,
          parts: {
            MascotPart.palms: 1,
            MascotPart.headY: -103,
            MascotPart.headX: 4,
            MascotPart.tilt: 0.1,
            MascotPart.mouth: 1,
            MascotPart.mouthOpen: 0.4,
            MascotPart.blush: 0.8,
            MascotPart.pupil: 0.8,
            MascotPart.pawLeftX: -46,
            MascotPart.pawLeftY: -88,
            MascotPart.paws: 1.15,
          },
        ),
        MascotPosture.purring => const _Shape(
          _Body.sit,
          _Tail.wrap,
          parts: {
            MascotPart.tailFront: 1,
            MascotPart.headX: -4,
            MascotPart.headY: -92,
            MascotPart.tilt: -0.2,
            MascotPart.eyeOpen: 0,
            MascotPart.eyeBend: 0.75,
            MascotPart.mouth: 0.9,
            MascotPart.blush: 1,
            MascotPart.earsFlat: 0.2,
            MascotPart.hindPaws: 0,
          },
        ),
        MascotPosture.wow => const _Shape(
          _Body.tall,
          _Tail.up,
          parts: {
            MascotPart.headY: -106,
            MascotPart.pitch: -0.3,
            MascotPart.eyeOpen: 1.15,
            MascotPart.pupil: 1,
            MascotPart.mouth: 0.4,
            MascotPart.mouthOpen: 0.8,
            MascotPart.blush: 0.5,
            MascotPart.earLeft: 0.15,
            MascotPart.earRight: 0.15,
            MascotPart.pawLeftX: -13,
            MascotPart.pawLeftY: -42,
            MascotPart.pawRightX: 13,
            MascotPart.pawRightY: -42,
          },
        ),
      }),
  };

  static const _tucked = {
    MascotPart.tailFront: 1.0,
    MascotPart.headY: -68.0,
    MascotPart.earLeft: 0.12,
    MascotPart.earRight: 0.12,
    MascotPart.arms: 0.0,
    MascotPart.paws: 0.75,
    MascotPart.pawLeftY: 1.0,
    MascotPart.pawRightY: 1.0,
    MascotPart.hindPaws: 0.0,
  };

  static const _rest = {
    MascotPart.headY: -97.0,
    MascotPart.eyeOpen: 1.0,
    MascotPart.lowerLid: 1.0,
    MascotPart.pupil: 0.55,
    MascotPart.mouth: 0.35,
    MascotPart.pawLeftX: -13.0,
    MascotPart.pawRightX: 13.0,
    MascotPart.arms: 1.0,
    MascotPart.paws: 1.0,
    MascotPart.hindX: 36.0,
    MascotPart.hindPaws: 1.0,
  };

  /// Gives [shape] Kairo's build ("Bolita"): wide, low and with a big head.
  static MascotPose _bolita(_Shape shape) {
    const width = 1.32;
    const height = 0.92;
    const headDrop = 14.0;
    final wide = shape.lying ? math.sqrt(width) : width;
    final d = MascotDraft(List.filled(MascotPart.values.length, 0));
    for (final MapEntry(:key, :value) in {..._rest, ...shape.parts}.entries) {
      d[key] = value;
    }
    for (final part in const [
      MascotPart.headX,
      MascotPart.pawLeftX,
      MascotPart.pawRightX,
      MascotPart.hindX,
    ]) {
      d[part] *= wide;
    }
    d[MascotPart.headY] = shape.lying
        ? d[MascotPart.headY] - 1
        : d[MascotPart.headY] * height + headDrop;
    d[MascotPart.arms] *= 0.9;
    for (final (i, (x, y)) in shape.body.points.indexed) {
      d.values[MascotPart.body(i)] = x * wide;
      d.values[MascotPart.body(i) + 1] = y < 0 ? y * height : y;
    }
    for (final (i, (x, y)) in shape.tail.points.indexed) {
      d.values[MascotPart.tail(i)] = x * (i == 0 ? wide : (wide * 0.65 + 0.35));
      d.values[MascotPart.tail(i) + 1] = y;
    }
    return d.build();
  }

  @override
  bool operator ==(Object other) =>
      other is MascotPose && listEquals(other.values, values);

  @override
  int get hashCode => Object.hashAll(values);
}

/// A pose being worked on: behaviors and the controller write here.
extension type MascotDraft(List<double> values) {
  MascotDraft.of(MascotPose pose) : this(List.of(pose.values));

  double operator [](MascotPart part) => values[part.index];
  void operator []=(MascotPart part, double value) =>
      values[part.index] = value;

  /// Moves every value a fraction [t] of the way to [pose].
  void blend(MascotPose pose, double t) {
    for (var i = 0; i < values.length; i++) {
      values[i] += (pose.values[i] - values[i]) * t;
    }
  }

  /// Moves one [part] a fraction [t] of the way to [value].
  void toward(MascotPart part, double value, double t) =>
      this[part] += (value - this[part]) * t;

  MascotPose build() => MascotPose(values);
}

class _Shape {
  const _Shape(
    this.body,
    this.tail, {
    this.parts = const {},
    this.lying = false,
  });

  final _Body body;
  final _Tail tail;
  final Map<MascotPart, double> parts;
  final bool lying;
}

typedef _P = (double, double);

enum _Body {
  sit([(0, -88), (20, -81), (33, -61), (43, -38), (50, -16), (39, 0), (0, 2)]),
  tall([(0, -94), (19, -87), (31, -64), (41, -39), (48, -16), (38, 0), (0, 2)]),
  loaf([(0, -62), (28, -58), (47, -45), (56, -27), (55, -8), (41, 1), (0, 2)]),
  low([(0, -68), (24, -63), (38, -47), (47, -27), (50, -9), (38, 1), (0, 2)]),
  stand([
    (0, -106),
    (20, -100),
    (35, -82),
    (42, -60),
    (41, -38),
    (30, -24),
    (0, -21),
  ]),
  stretch([
    (12, -82),
    (34, -84),
    (50, -68),
    (52, -46),
    (46, -26),
    (30, -16),
    (0, -6),
    (-26, -1),
    (-36, -6),
    (-36, -22),
    (-28, -40),
    (-10, -64),
  ]),
  lie([
    (8, -50),
    (38, -53),
    (62, -43),
    (73, -25),
    (69, -6),
    (46, 1),
    (0, 2),
    (-32, 1),
    (-46, -5),
    (-47, -18),
    (-36, -33),
    (-14, -45),
  ]),
  curl([
    (6, -58),
    (34, -55),
    (56, -42),
    (66, -23),
    (60, -5),
    (38, 2),
    (0, 3),
    (-34, 2),
    (-56, -6),
    (-60, -23),
    (-48, -41),
    (-24, -54),
  ]);

  const _Body(this._half);

  final List<_P> _half;

  /// Symmetric bodies list only their right side.
  List<_P> get points => _half.length == MascotPart.bodyPoints
      ? _half
      : [..._half, for (var i = 5; i > 0; i--) (-_half[i].$1, _half[i].$2)];
}

enum _Tail {
  out([(36, -10), (62, -7), (80, -22), (79, -46), (68, -62)]),
  up([(34, -12), (58, -15), (68, -42), (63, -72), (74, -94)]),
  high([(36, -62), (54, -74), (62, -96), (56, -118), (66, -134)]),
  wrap([(50, -12), (64, 0), (42, 6), (14, 6), (-14, 3)]),
  limp([(64, -12), (82, -3), (74, 5), (50, 7), (28, 6)]),
  nose([(56, -20), (62, 0), (28, 9), (-14, 8), (-42, -5)]);

  const _Tail(this.points);

  final List<_P> points;
}
