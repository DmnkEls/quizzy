import 'package:material_ui/material_ui.dart';

/// Alle Farben der App. Nur hier stehen Hex-Werte (Plan Abschnitt 0, Regel 8).
abstract final class AppColors {
  // Hintergrund und Flächen (Nachtblau)
  static const Color background = Color(0xFF0E1424);
  static const Color surface = Color(0xFF171F33);
  static const Color surfaceHigh = Color(0xFF1F2A44);
  static const Color outline = Color(0xFF2A3654);

  // Akzente
  static const Color gold = Color(0xFFE3B65B);
  static const Color turquoise = Color(0xFF3CC8B4);
  static const Color coral = Color(0xFFE5636B);
  static const Color goldLight = Color(0xFFF4CD78);
  static const Color goldDark = Color(0xFFD9A441);

  // Text
  static const Color textPrimary = Color(0xFFF2F4F8);
  static const Color textMuted = Color(0xFF9AA3B8);

  // Effekte
  static const Color shadow = Color(0x73000000);
}
