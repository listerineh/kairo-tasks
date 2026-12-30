import 'package:flutter/material.dart';

import '../../../domain/mascot/mascot_mood.dart';
import 'kairo_mascot.dart';

/// Kairo peeking over the line below him: only his head shows. Decorative,
/// for the forms.
class KairoPeek extends StatelessWidget {
  const KairoPeek({required this.mood, super.key});

  final MascotMood mood;

  static const _size = 84.0;

  // The part of his box between the ears and the chin.
  static const _from = 0.2;
  static const _to = 0.76;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ClipRect(
        child: SizedBox(
          width: _size,
          height: _size * (_to - _from),
          child: OverflowBox(
            alignment: Alignment.topCenter,
            maxHeight: _size,
            child: Transform.translate(
              offset: const Offset(0, -_size * _from),
              child: KairoMascot(mood: mood, size: _size),
            ),
          ),
        ),
      ),
    );
  }
}
