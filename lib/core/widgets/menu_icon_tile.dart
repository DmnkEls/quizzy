import 'package:material_ui/material_ui.dart';

import '../theme/colors.dart';

/// Icon-Kachel für Menükarten: gold auf leicht getöntem Grund (Standard)
/// oder dunkles Symbol auf goldener Fläche (`filled`, für den Hauptbutton).
class MenuIconTile extends StatelessWidget {
  const MenuIconTile({
    super.key,
    required this.glyph,
    this.filled = false,
    this.enabled = true,
  });

  /// Meist ein `Icon`, für das Duell ein `Text('VS')`.
  final Widget glyph;
  final bool filled;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final Color foreground;
    final BoxDecoration decoration;

    if (filled) {
      foreground = const Color(0xFF0E1424);
      decoration = BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.goldLight, AppColors.goldDark],
        ),
        borderRadius: BorderRadius.circular(14),
      );
    } else if (enabled) {
      foreground = AppColors.gold;
      decoration = BoxDecoration(
        color: AppColors.gold.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      );
    } else {
      foreground = AppColors.textMuted;
      decoration = BoxDecoration(
        color: AppColors.textMuted.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      );
    }

    return SizedBox(
      width: 44,
      height: 44,
      child: DecoratedBox(
        decoration: decoration,
        child: Center(
          child: IconTheme(
            data: IconThemeData(color: foreground, size: 24),
            child: DefaultTextStyle(
              style: TextStyle(
                color: foreground,
                fontWeight: FontWeight.w800,
                fontSize: 13,
                letterSpacing: 0.5,
              ),
              child: glyph,
            ),
          ),
        ),
      ),
    );
  }
}
