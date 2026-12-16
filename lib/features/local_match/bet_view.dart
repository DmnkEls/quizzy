import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/joker_badge.dart';
import '../../core/widgets/player_dot.dart';
import '../../domain/match/match_config.dart';
import '../../domain/match/match_state.dart';
import 'local_match_controller.dart';

/// Wetteinsatz step before each question: the current player picks 1 to 3
/// points. The question itself appears after the choice.
class BetView extends ConsumerWidget {
  const BetView({super.key, required this.match});

  final MatchState match;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final question = match.currentQuestion;
    final total = match.currentQuestions.length;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Row(
          children: [
            PlayerLabel(index: match.currentPlayer, text: match.current.name),
            const Spacer(),
            Text(
              S.questionProgress(match.questionIndex + 1, total),
              style: textTheme.bodySmall,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        if (question != null && question.isJoker) ...[
          const Align(
            alignment: Alignment.centerLeft,
            child: JokerBadge(showDoublePoints: true),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Text(S.betTitle, style: textTheme.headlineMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(S.betText, style: textTheme.bodySmall),
        const SizedBox(height: AppSpacing.lg),
        for (var bet = 1; bet <= MatchConfig.maxBet; bet++) ...[
          _BetTile(
            bet: bet,
            onTap: () =>
                ref.read(localMatchControllerProvider.notifier).placeBet(bet),
          ),
          const SizedBox(height: AppSpacing.md - 4),
        ],
      ],
    );
  }
}

class _BetTile extends StatelessWidget {
  const _BetTile({required this.bet, required this.onTap});

  final int bet;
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
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.lg,
          ),
          child: Row(
            children: [
              Text(
                '$bet',
                style: textTheme.headlineMedium?.copyWith(
                  color: AppColors.gold,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(S.betOption(bet), style: textTheme.titleLarge),
              ),
              const Icon(Icons.chevron_right, color: AppColors.gold),
            ],
          ),
        ),
      ),
    );
  }
}
