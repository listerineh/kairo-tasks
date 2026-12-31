import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';
import '../extensions/context_extensions.dart';
import 'pressable.dart';

/// A 44 pt white circle with an icon, in the header of a page. [dot] marks
/// that something waits behind it; say what in [label].
class KairoRoundButton extends StatelessWidget {
  const KairoRoundButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.dot = false,
    super.key,
  });

  final IconData icon;

  /// What a screen reader says.
  final String label;

  /// Null disables it.
  final VoidCallback? onPressed;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final circle = Container(
      width: AppSpacing.minTouchTarget,
      height: AppSpacing.minTouchTarget,
      decoration: ShapeDecoration(
        color: colors.surface,
        shape: CircleBorder(side: BorderSide(color: colors.separator)),
      ),
      child: Icon(icon, size: 20, color: colors.label),
    );
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onPressed: onPressed,
        child: dot
            ? Stack(
                children: [
                  circle,
                  PositionedDirectional(
                    top: 0,
                    end: 0,
                    child: Container(
                      width: 13,
                      height: 13,
                      decoration: BoxDecoration(
                        color: colors.apricot,
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.background, width: 2),
                      ),
                    ),
                  ),
                ],
              )
            : circle,
      ),
    );
  }
}
