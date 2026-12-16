import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../core/utils/estimate_format.dart';
import '../../core/widgets/answer_tile.dart';
import '../../core/widgets/joker_badge.dart';
import '../../data/models/answered_question.dart';
import '../../domain/match/match_state.dart';
import '../local_match/local_match_controller.dart';

/// All questions of both players with their answers (task 2.11).
class ReviewScreen extends ConsumerWidget {
  const ReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final match = ref.watch(localMatchControllerProvider);
    if (match == null || match.phase != MatchPhase.result) {
      return Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => context.go('/'),
            child: const Text(S.backToHome),
          ),
        ),
      );
    }
    return DefaultTabController(
      length: match.players.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(S.titleReview),
          bottom: TabBar(
            indicatorColor: AppColors.gold,
            labelColor: AppColors.textPrimary,
            unselectedLabelColor: AppColors.textMuted,
            tabs: [for (final p in match.players) Tab(text: p.name)],
          ),
        ),
        body: TabBarView(
          children: [
            for (var p = 0; p < match.players.length; p++)
              _PlayerReview(match: match, player: p),
          ],
        ),
      ),
    );
  }
}

class _PlayerReview extends StatelessWidget {
  const _PlayerReview({required this.match, required this.player});

  final MatchState match;
  final int player;

  @override
  Widget build(BuildContext context) {
    final answers = match.answersOf(player);
    final questions = match.questions[player] ?? const [];
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: answers.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.lg),
      itemBuilder: (context, i) => _ReviewCard(
        number: i + 1,
        answer: answers[i],
        explanation: i < questions.length
            ? questions[i].question.explanation
            : null,
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.number,
    required this.answer,
    required this.explanation,
  });

  final int number;
  final AnsweredQuestion answer;
  final String? explanation;

  AnswerTileState _state(int i) {
    if (i == answer.chosenIndex) {
      return answer.isCorrect ? AnswerTileState.correct : AnswerTileState.wrong;
    }
    if (i == answer.correctIndex) return AnswerTileState.revealedCorrect;
    return AnswerTileState.idle;
  }

  /// Schätzfrage: the typed number, the correct value and the outcome.
  Widget _estimateLines(TextTheme textTheme) {
    final unit = answer.unit ?? '';
    final guess = answer.guess;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          guess == null
              ? S.netEstimateNoAnswer
              : S.netEstimateYours(formatEstimate(guess), unit),
          style: textTheme.titleSmall,
        ),
        Text(
          S.netEstimateCorrect(answer.shownAnswers.first, unit),
          style: textTheme.titleSmall?.copyWith(color: AppColors.gold),
        ),
        Text(
          answer.isCorrect ? S.netEstimateWon : S.netEstimateLost,
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final text = explanation;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: answer.isJoker ? AppColors.gold : AppColors.outline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('$number', style: textTheme.labelLarge),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(answer.categoryName, style: textTheme.labelMedium),
              ),
              if (answer.isJoker) const JokerBadge(),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(answer.questionText, style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md - 4),
          if (answer.isEstimate)
            _estimateLines(textTheme)
          else
            for (var i = 0; i < answer.shownAnswers.length; i++) ...[
              AnswerTile(text: answer.shownAnswers[i], state: _state(i)),
              const SizedBox(height: AppSpacing.sm),
            ],
          if (!answer.isEstimate && answer.chosenIndex == null)
            Text(
              S.timeUp,
              style: textTheme.titleSmall?.copyWith(color: AppColors.coral),
            ),
          if (text != null && text.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(S.reviewExplanation, style: textTheme.labelMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(text, style: textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}
