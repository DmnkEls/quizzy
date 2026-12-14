import 'package:material_ui/material_ui.dart';

import 'colors.dart';

/// Schriften: Sora für Überschriften und Logo, Inter für Fließtext.
abstract final class AppFonts {
  static const String heading = 'Sora';
  static const String body = 'Inter';
}

/// Baut das TextTheme aus den beiden Schriften.
abstract final class AppTypography {
  static TextTheme textTheme() {
    const heading = TextStyle(
      fontFamily: AppFonts.heading,
      color: AppColors.textPrimary,
      letterSpacing: -0.5,
    );
    const body = TextStyle(
      fontFamily: AppFonts.body,
      color: AppColors.textPrimary,
    );
    return TextTheme(
      displayLarge: heading.copyWith(fontSize: 52, fontWeight: FontWeight.w800),
      displayMedium: heading.copyWith(
        fontSize: 44,
        fontWeight: FontWeight.w800,
      ),
      displaySmall: heading.copyWith(fontSize: 36, fontWeight: FontWeight.w700),
      headlineLarge: heading.copyWith(
        fontSize: 32,
        fontWeight: FontWeight.w700,
      ),
      headlineMedium: heading.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w700,
      ),
      headlineSmall: heading.copyWith(
        fontSize: 24,
        fontWeight: FontWeight.w700,
      ),
      titleLarge: heading.copyWith(fontSize: 20, fontWeight: FontWeight.w600),
      titleMedium: body.copyWith(fontSize: 17, fontWeight: FontWeight.w600),
      titleSmall: body.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
      bodyLarge: body.copyWith(fontSize: 16, height: 1.45),
      bodyMedium: body.copyWith(fontSize: 15, height: 1.45),
      bodySmall: body.copyWith(
        fontSize: 13,
        height: 1.4,
        color: AppColors.textMuted,
      ),
      labelLarge: body.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
      labelMedium: body.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
      labelSmall: body.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.8,
      ),
    );
  }
}
