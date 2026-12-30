import 'dart:ui';

/// Kairo's colors. The same on every theme: he is a calico.
abstract final class MascotPalette {
  static const fur = Color(0xFFFCF9F4);
  static const ruff = Color(0xFFFFFFFF);
  static const outline = Color(0xFFB9A78F);
  static const shade = Color(0xFFC4A47E);
  static const orange = Color(0xFFE8964B);
  static const orangeStrand = Color(0xFFCD7831);
  static const black = Color(0xFF2D2F35);
  static const blackStrand = Color(0xFF4F525A);
  static const feature = Color(0xFF1A1B1E);
  static const irisLight = Color(0xFFD2E88A);
  static const iris = Color(0xFFB5D364);
  static const irisEdge = Color(0xFF6F9A33);
  static const nose = Color(0xFFE58F86);
  static const tongue = Color(0xFFEE9A90);
  static const mouth = Color(0xFF6A332F);
  static const innerEar = Color(0xFFEBB3A6);
  static const blush = Color(0xFFEC8C7C);

  /// Mid-tone, so they show on white and on ink.
  static const whiskers = Color(0xCC8F8270);

  /// Closed lid on the black patch, where a dark line would vanish.
  static const lidOnBlack = Color(0xFFEADFCD);
  static const progress = Color(0xFFFFF6E8);
  static const shadow = Color(0x1F3C3022);
}
