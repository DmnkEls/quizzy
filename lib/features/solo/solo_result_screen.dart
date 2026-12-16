import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';
import '../../data/models/answered_question.dart';
import '../../data/models/match_record.dart';
import '../../data/providers.dart';
import '../../domain/solo/solo_engine.dart';
import 'solo_controller.dart';
import 'solo_setup_screen.dart';

/// Points, the best result so far and every answered question of a solo run.
class SoloResultScreen extends ConsumerWidget {
  const SoloResultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(soloControllerProvider);
    if (s == null || !s.finished) {
      return Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => context.go('/'),
            child: const Text(S.backToHome),
          ),
        ),
      );
    }
    final score = SoloScoring.score(s.mode, s.answers);
    final history = ref.watch(historyProvider).value ?? const <MatchRecord>[];
    final best = bestSoloScore(
      history,
      s.mode,
      categoryName: s.mode == SoloMode.single ? s.category?.name : null,
    );
    final textTheme = Theme.of(context).textTheme;
    final controller = ref.read(soloControllerProvider.notifier);

    void toHome() {
      controller.abort();
      context.go('/');
    }

    void playAgain() {
      final mode = s.mode;
      controller.abort();
      context.go('/play/solo?mode=${mode.name}');
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) toHome();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(soloModeTitle(s.mode)),
          automaticallyImplyLeading: false,
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Text(
                '${score.points}',
                style: textTheme.displayLarge?.copyWith(color: AppColors.gold),
                textAlign: TextAlign.center,
              ),
              Text(
                S.soloPoints,
                style: textTheme.labelLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                switch (s.mode) {
                  SoloMode.single => S.soloSingleResult(score.correct),
                  SoloMode.survival => S.soloSurvivalResult(score.correct),
                  SoloMode.blitz => S.soloCorrectWrong(
                    score.correct,
                    score.wrong,
                  ),
                },
                style: textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              if (best != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  S.soloBest(best),
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.textMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(label: S.soloPlayAgain, onPressed: playAgain),
              const SizedBox(height: AppSpacing.sm + 2),
              SecondaryButton(label: S.backToHome, onPressed: toHome),
              const SizedBox(height: AppSpacing.lg),
              Text(S.soloReviewTitle, style: textTheme.titleLarge),
              const SizedBox(height: AppSpacing.md),
              for (final a in s.answers) ...[
                _ReviewTile(answer: a),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.answer});

  final AnsweredQuestion answer;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final chosen = answer.chosenIndex;
    final correct = answer.isCorrect;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                correct ? Icons.check_circle : Icons.cancel,
                color: correct ? AppColors.turquoise : AppColors.coral,
                size: 20,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(answer.categoryName, style: textTheme.labelMedium),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(answer.questionText, style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          Text(
            chosen == null
                ? S.soloNoAnswer
                : S.soloYourAnswer(answer.shownAnswers[chosen]),
            style: textTheme.bodySmall,
          ),
          if (!correct)
            Text(
              S.soloRightAnswer(answer.shownAnswers[answer.correctIndex]),
              style: textTheme.bodySmall?.copyWith(color: AppColors.turquoise),
            ),
        ],
      ),
    );
  }
}
