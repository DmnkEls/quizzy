import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../strings.dart';
import '../theme/colors.dart';

/// The app icon (logo variant A) with optional wordmark below.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 112, this.showWordmark = true});

  static const String iconAsset = 'assets/branding/app_icon.svg';

  final double size;
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final icon = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.23),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: size * 0.3,
            offset: Offset(0, size * 0.15),
          ),
        ],
      ),
      child: SvgPicture.asset(
        iconAsset,
        width: size,
        height: size,
        semanticsLabel: S.appName,
      ),
    );
    if (!showWordmark) return icon;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        SizedBox(height: size * 0.2),
        Text(
          S.appName,
          style: Theme.of(context).textTheme.displayLarge
              ?.copyWith(letterSpacing: -1.5),
        ),
      ],
    );
  }
}
