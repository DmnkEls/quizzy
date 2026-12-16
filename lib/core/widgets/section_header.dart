import 'package:material_ui/material_ui.dart';

import '../theme/colors.dart';
import '../theme/spacing.dart';

/// Small upper-case label above a group of content.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Semantics(
        header: true,
        child: Text(
          title.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: AppColors.textMuted),
        ),
      ),
    );
  }
}
