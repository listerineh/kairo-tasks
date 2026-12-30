import '../../../domain/mascot/mascot_mood.dart';
import 'mascot_pose.dart';

/// How Kairo gets from one body to another. Between sitting and lying he
/// first gathers himself low on his paws, so he lies down and gets up
/// instead of melting from one drawing into the other.
abstract final class MascotTransition {
  /// Seconds he stays gathered.
  static const gather = 0.22;

  /// The pose to aim for [elapsed] seconds after the mood changed.
  static MascotPose target(MascotMood from, MascotMood to, double elapsed) {
    final goal = MascotPose.forMood(to);
    if (elapsed >= gather || from.isLying == to.isLying) return goal;
    final low = MascotPose.forMood(MascotMood.worried);
    // Only the body gathers: the face already feels the new mood.
    return goal.edit((d) {
      for (
        var i = MascotPart.body0X.index;
        i <= MascotPart.body11Y.index;
        i++
      ) {
        d.values[i] = low.values[i];
      }
      for (final part in const [
        MascotPart.headX,
        MascotPart.headY,
        MascotPart.arms,
        MascotPart.paws,
        MascotPart.pawLeftX,
        MascotPart.pawRightX,
      ]) {
        d[part] = low[part];
      }
    });
  }
}

extension MascotMoodBody on MascotMood {
  /// Whether this mood has him lying down.
  bool get isLying => this == MascotMood.sad || this == MascotMood.sleeping;
}
