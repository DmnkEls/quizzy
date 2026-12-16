import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/category_icon.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/models/match_record.dart';
import '../../data/models/question_set.dart';
import '../../data/providers.dart';
import '../../domain/pool/question_pool.dart';
import '../../domain/solo/solo_engine.dart';
import 'solo_controller.dart';

/// Setup of an Einzelspieler, Blitzrunde or Survival run. Einzelspieler lets
/// the player choose a category, the endless modes start at once.
class SoloSetupScreen extends ConsumerWidget {
  const SoloSetupScreen({super.key, required this.mode});

  final SoloMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sets = ref.watch(setsProvider).value ?? const <QuestionSet>[];
    final pool = QuestionPool.fromSets(sets.where((s) => s.enabled).toList());
    final history = ref.watch(historyProvider).value ?? const <MatchRecord>[];

    return Scaffold(
      appBar: AppBar(title: Text(soloModeTitle(mode))),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: switch (mode) {
          SoloMode.single => _categoryList(context, ref, pool, history),
          _ => [
            Text(
              mode == SoloMode.blitz ? S.soloBlitzIntro : S.soloSurvivalIntro,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            _BestLine(best: bestSoloScore(history, mode)),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: S.soloStart,
              icon: mode == SoloMode.blitz ? Icons.bolt : Icons.favorite,
              onPressed: pool.questionCount > 0
                  ? () => _start(context, ref, pool)
                  : null,
            ),
            if (pool.questionCount == 0) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                S.soloNoQuestions,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        },
      ),
    );
  }

  List<Widget> _categoryList(
    BuildContext context,
    WidgetRef ref,
    QuestionPool pool,
    List<MatchRecord> history,
  ) {
    final playable = pool.playableCategories(SoloRules.minQuestions);
    final textTheme = Theme.of(context).textTheme;
    if (playable.isEmpty) {
      return [Text(S.soloNoCategory, style: textTheme.bodyLarge)];
    }
    return [
      Text(S.soloSingleIntro, style: textTheme.bodyLarge),
      const SizedBox(height: AppSpacing.lg),
      for (final c in playable) ...[
        AppCard(
          onTap: () => _start(context, ref, pool, category: c),
          child: Row(
            children: [
              Icon(categoryIcon(c.icon), color: AppColors.gold),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.name, style: textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      S.soloCategoryCount(c.questions.length),
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              _BestLine(
                best: bestSoloScore(history, mode, categoryName: c.name),
                compact: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm + 2),
      ],
    ];
  }

  Future<void> _start(
    BuildContext context,
    WidgetRef ref,
    QuestionPool pool, {
    PoolCategory? category,
  }) async {
    final memory = await ref.read(playMemoryProvider.future);
    ref
        .read(soloControllerProvider.notifier)
        .start(mode: mode, pool: pool, category: category, memory: memory);
    if (context.mounted) context.go('/play/solo/game');
  }
}

/// Title of a solo mode, shared by the screens.
String soloModeTitle(SoloMode mode) => switch (mode) {
  SoloMode.single => S.modeSingle,
  SoloMode.blitz => S.modeBlitz,
  SoloMode.survival => S.modeSurvival,
};

class _BestLine extends StatelessWidget {
  const _BestLine({required this.best, this.compact = false});

  final int? best;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium
        ?.copyWith(color: best == null ? AppColors.textMuted : AppColors.gold);
    final text = best == null
        ? S.soloBestNone
        : compact
        ? '${best!}'
        : S.soloBest(best!);
    return Text(text, style: style, textAlign: TextAlign.end);
  }
}
