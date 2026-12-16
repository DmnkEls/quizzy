import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/category_icon.dart';
import '../../core/widgets/player_dot.dart';
import '../../domain/match/match_state.dart';
import 'local_match_controller.dart';

/// Four category cards that fly in one after another (task 2.7).
class CategoryView extends ConsumerWidget {
  const CategoryView({super.key, required this.match});

  final MatchState match;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        PlayerLabel(
          index: match.currentPlayer,
          text: S.turnOf(match.current.name),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(S.categoryTitle, style: textTheme.headlineMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(S.categorySubtitle, style: textTheme.bodySmall),
        const SizedBox(height: AppSpacing.lg),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: AppSpacing.md - 4,
          crossAxisSpacing: AppSpacing.md - 4,
          childAspectRatio: 0.95,
          children: [
            for (var i = 0; i < match.categoryOptions.length; i++)
              _FlyIn(
                delay: i * 70,
                child: _CategoryCard(
                  name: match.categoryOptions[i].name,
                  icon: match.categoryOptions[i].icon,
                  count: match.categoryOptions[i].questions.length,
                  onTap: () => ref
                      .read(localMatchControllerProvider.notifier)
                      .chooseCategory(match.categoryOptions[i].id),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.name,
    required this.icon,
    required this.count,
    required this.onTap,
  });

  final String name;
  final String icon;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md + 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(categoryIcon(icon), color: AppColors.gold),
              ),
              const Spacer(),
              Text(
                name,
                style: textTheme.titleMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(S.categoryCount(count), style: textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

/// Slides a child up and fades it in after [delay] milliseconds.
class _FlyIn extends StatelessWidget {
  const _FlyIn({required this.delay, required this.child});

  final int delay;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final total = 380 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutBack),
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 40),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
