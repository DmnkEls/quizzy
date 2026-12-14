import 'package:material_ui/material_ui.dart';

import '../theme/colors.dart';
import '../theme/spacing.dart';

/// Color of a player: gold for the first, turquoise for the second.
Color playerColor(int index) =>
    index == 0 ? AppColors.gold : AppColors.turquoise;

/// Small colored dot followed by a label, e.g. "Lena ist dran".
class PlayerLabel extends StatelessWidget {
  const PlayerLabel({super.key, required this.index, required this.text});

  final int index;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: playerColor(index),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(text, style: Theme.of(context).textTheme.titleSmall),
      ],
    );
  }
}
