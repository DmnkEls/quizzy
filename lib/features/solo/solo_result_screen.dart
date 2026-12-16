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

/// Points, best result so far and the answered questions of every player.
class SoloResultScreen extends ConsumerWidget {
  const SoloResultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(soloControllerProvider);
    if (session == null || !session.allDone) {
      return Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => context.go('/'),
            child: const Text(S.backToHome),
          ),
        ),
      );
    }
    final rule = session.rule;
    final scores = [
      for (final r in session.runs) SoloScoring.score(rule, r.answers),
    ];
    final history = ref.watch(historyProvider).value ?? const <MatchRecord>[];
    final best = session.isSolo
        ? bestSoloScore(
            history,
            rule,
            categoryName: rule == RunRule.classic
                ? session.category?.name
                : null,
          )
        : null;
    final textTheme = Theme.of(context).textTheme;
    final controller = ref.read(soloControllerProvider.notifier);

    void toHome() {
      controller.abort();
      context.go('/');
    }

    void playAgain() {
      controller.abort();
      context.go('/play/rules?players=${session.isSolo ? 'solo' : 'local'}');
    }

    final winner = _winner(session, scores);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) toHome();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(ruleTitle(rule)),
          automaticallyImplyLeading: false,
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              if (session.isSolo) ...[
                Text(
                  '${scores.first.points}',
                  style: textTheme.displayLarge?.copyWith(
                    color: AppColors.gold,
                  ),
                  textAlign: TextAlign.center,
                ),
                Text(
                  S.soloPoints,
                  style: textTheme.labelLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  switch (rule) {
                    RunRule.classic => S.soloSingleResult(scores.first.correct),
                    RunRule.survival => S.soloSurvivalResult(
                      scores.first.correct,
                    ),
                    RunRule.blitz => S.soloCorrectWrong(
                      scores.first.correct,
                      scores.first.wrong,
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
              ] else ...[
                Text(
                  winner == null ? S.drawTitle : S.winnerTitle(winner),
                  style: textTheme.displaySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                for (var i = 0; i < session.names.length; i++)
                  AppCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            session.names[i],
                            style: textTheme.titleMedium,
                          ),
                        ),
                        Text(
                          '${scores[i].points}',
                          style: textTheme.titleLarge?.copyWith(
                            color: AppColors.gold,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(label: S.soloPlayAgain, onPressed: playAgain),
              const SizedBox(height: AppSpacing.sm + 2),
              SecondaryButton(label: S.backToHome, onPressed: toHome),
              for (var i = 0; i < session.names.length; i++) ...[
                const SizedBox(height: AppSpacing.lg),
                Text(
                  session.isSolo
                      ? S.soloReviewTitle
                      : '${S.soloReviewTitle}: ${session.names[i]}',
                  style: textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.md),
                for (final a in session.runs[i].answers) ...[
                  _ReviewTile(answer: a),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Name of the winner of two runs; `null` for solo or a draw.
  String? _winner(SoloSession session, List<SoloScore> scores) {
    if (session.names.length != 2) return null;
    if (scores[0].points == scores[1].points) return null;
    return scores[0].points > scores[1].points
        ? session.names[0]
        : session.names[1];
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
