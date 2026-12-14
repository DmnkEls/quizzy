import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/player_dot.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';
import '../../domain/match/match_state.dart';
import '../../domain/match/scoring.dart';
import '../local_match/local_match_controller.dart';

/// Winner, points and stats of a finished match (task 2.10).
class ResultScreen extends ConsumerWidget {
  const ResultScreen({super.key});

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
    final result = Scoring.result(match);
    final winner = result.winner;
    final textTheme = Theme.of(context).textTheme;
    final controller = ref.read(localMatchControllerProvider.notifier);

    void toMenu() {
      controller.abort();
      context.go('/');
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) toMenu();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text(S.titleResult),
          automaticallyImplyLeading: false,
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              const SizedBox(height: AppSpacing.md),
              Center(
                child: _Trophy(
                  color: winner == null
                      ? AppColors.textMuted
                      : playerColor(winner),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                winner == null
                    ? S.drawTitle
                    : S.winnerTitle(match.players[winner].name),
                style: textTheme.displaySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  for (var p = 0; p < match.players.length; p++) ...[
                    Expanded(
                      child: _PlayerColumn(
                        index: p,
                        name: match.players[p].name,
                        score: result.scores[p],
                        total: match.questions[p]?.length ?? 0,
                        isWinner: winner == p,
                      ),
                    ),
                    if (p == 0) const SizedBox(width: AppSpacing.md - 4),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              PrimaryButton(
                label: S.resultRematch,
                onPressed: () {
                  controller.rematch();
                  context.go('/play/local/game');
                },
              ),
              const SizedBox(height: AppSpacing.md - 4),
              SecondaryButton(
                label: S.resultReview,
                onPressed: () => context.push('/play/result/review'),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextButton(onPressed: toMenu, child: const Text(S.resultMenu)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Trophy extends StatelessWidget {
  const _Trophy({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.4, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.elasticOut,
      builder: (context, t, child) => Transform.scale(scale: t, child: child),
      child: Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.emoji_events, size: 52, color: color),
      ),
    );
  }
}

class _PlayerColumn extends StatelessWidget {
  const _PlayerColumn({
    required this.index,
    required this.name,
    required this.score,
    required this.total,
    required this.isWinner,
  });

  final int index;
  final String name;
  final PlayerScore score;
  final int total;
  final bool isWinner;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = playerColor(index);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: isWinner ? color : AppColors.surface,
          width: 2,
        ),
      ),
      child: Column(
        children: [
          PlayerLabel(index: index, text: name),
          const SizedBox(height: AppSpacing.md - 4),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: score.points.toDouble()),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => Text(
              '${v.round()}',
              style: textTheme.displayMedium?.copyWith(color: color),
            ),
          ),
          Text(S.resultPoints, style: textTheme.bodySmall),
          const SizedBox(height: AppSpacing.md),
          _Stat(
            label: S.resultCorrect,
            value: S.resultFraction(score.correct, total),
          ),
          _Stat(
            label: S.resultJoker,
            value: switch (score.jokerCorrect) {
              null => '–',
              true => S.resultJokerRight,
              false => S.resultJokerWrong,
            },
          ),
          _Stat(
            label: S.resultAvgTime,
            value: S.seconds(score.averageTimeMs / 1000),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(child: Text(label, style: textTheme.bodySmall)),
          Text(value, style: textTheme.titleSmall),
        ],
      ),
    );
  }
}
