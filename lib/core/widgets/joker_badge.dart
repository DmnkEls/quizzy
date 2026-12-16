import 'package:material_ui/material_ui.dart';

import '../strings.dart';
import '../theme/colors.dart';
import '../theme/spacing.dart';

/// Gold badge that marks the opponent-chosen question ("Gegnerfrage").
class JokerBadge extends StatelessWidget {
  const JokerBadge({super.key, this.showDoublePoints = false});

  final bool showDoublePoints;

  @override
  Widget build(BuildContext context) {
    final label = showDoublePoints
        ? '${S.jokerName} · ${S.jokerDoublePoints}'
        : S.jokerName;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md - 4,
        vertical: AppSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: AppColors.gold.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.bolt, size: 16, color: AppColors.gold),
          const SizedBox(width: AppSpacing.xs),
          Text(
            label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.fade,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: AppColors.gold, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
