import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/answer_tile.dart';
import '../../core/widgets/estimate_block.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/joker_badge.dart';
import '../../core/widgets/player_dot.dart';
import '../../data/models/answered_question.dart';
import '../../data/providers.dart';
import '../../domain/match/match_state.dart';
import 'local_match_controller.dart';

/// One question with timer, answers and feedback (task 2.9).
///
/// The timer runs here: an [AnimationController] drives the bar and a
/// [Stopwatch] measures the answer time. Both pause while the app is in the
/// background.
class QuestionView extends ConsumerStatefulWidget {
  const QuestionView({super.key, required this.match});

  final MatchState match;

  @override
  ConsumerState<QuestionView> createState() => _QuestionViewState();
}

class _QuestionViewState extends ConsumerState<QuestionView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _timer;
  final Stopwatch _stopwatch = Stopwatch();
  late final AppLifecycleListener _lifecycle;

  int? get _limitMs {
    final s = widget.match.config.timeLimitSeconds;
    return s == null ? null : s * 1000;
  }

  @override
  void initState() {
    super.initState();
    _timer = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _timeUp();
      });
    _lifecycle = AppLifecycleListener(onHide: _pause, onShow: _resume);
    _startQuestion();
  }

  @override
  void didUpdateWidget(QuestionView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.match;
    final now = widget.match;
    if (old.questionIndex != now.questionIndex ||
        old.currentPlayer != now.currentPlayer) {
      _startQuestion();
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _timer.dispose();
    super.dispose();
  }

  void _startQuestion() {
    _stopwatch
      ..reset()
      ..start();
    final limit = _limitMs;
    if (limit != null) {
      _timer
        ..duration = Duration(milliseconds: limit)
        ..forward(from: 0);
    }
  }

  void _pause() {
    if (widget.match.currentAnswer != null) return;
    _stopwatch.stop();
    _timer.stop();
  }

  void _resume() {
    if (widget.match.currentAnswer != null || !mounted) return;
    _stopwatch.start();
    if (_limitMs != null) _timer.forward();
  }

  void _timeUp() {
    if (widget.match.currentAnswer != null) return;
    _finish(null, _limitMs ?? _stopwatch.elapsedMilliseconds);
  }

  void _choose(int index) {
    if (widget.match.currentAnswer != null) return;
    final limit = _limitMs;
    var ms = _stopwatch.elapsedMilliseconds;
    if (limit != null && ms > limit) ms = limit;
    _finish(index, ms);
  }

  /// Schätzfrage: the typed number, answered now.
  void _submitEstimate(double guess) {
    if (widget.match.currentAnswer != null) return;
    final limit = _limitMs;
    var ms = _stopwatch.elapsedMilliseconds;
    if (limit != null && ms > limit) ms = limit;
    _finish(null, ms, guess: guess);
  }

  void _finish(int? chosen, int ms, {double? guess}) {
    _stopwatch.stop();
    _timer.stop();
    final question = widget.match.currentQuestion;
    final haptics = ref.read(settingsProvider).value?.haptics ?? true;
    if (haptics && question != null) {
      if (chosen == question.correctIndex) {
        HapticFeedback.lightImpact();
      } else {
        HapticFeedback.mediumImpact();
      }
    }
    ref
        .read(localMatchControllerProvider.notifier)
        .answer(chosenIndex: chosen, timeMs: ms, guess: guess);
  }

  AnswerTileState _tileState(int index, PlayerQuestion q, int? chosen) {
    final answered = widget.match.currentAnswer != null;
    if (!answered) return AnswerTileState.idle;
    if (index == chosen) {
      return index == q.correctIndex
          ? AnswerTileState.correct
          : AnswerTileState.wrong;
    }
    if (index == q.correctIndex) return AnswerTileState.revealedCorrect;
    return AnswerTileState.idle;
  }

  Widget _estimateBlock(
    PlayerQuestion q,
    AnsweredQuestion? answer,
    TextTheme textTheme,
  ) {
    final unit = q.question.unit ?? '';
    if (answer == null) {
      return EstimateInput(unit: unit, onSubmit: _submitEstimate);
    }
    return EstimateVerdict(
      unit: unit,
      guess: answer.guess,
      correct: q.shownAnswers.first,
      won: answer.estimateWon,
      waitingText: S.estimateLocalWaiting,
    );
  }

  @override
  Widget build(BuildContext context) {
    final match = widget.match;
    final q = match.currentQuestion;
    if (q == null) return const SizedBox.shrink();
    final answer = match.currentAnswer;
    final answered = answer != null;
    final total = match.currentQuestions.length;
    final isLast = match.questionIndex == total - 1;
    final textTheme = Theme.of(context).textTheme;
    final explanation = q.question.explanation;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Row(
                children: [
                  PlayerLabel(
                    index: match.currentPlayer,
                    text: match.current.name,
                  ),
                  const Spacer(),
                  Text(
                    S.questionProgress(match.questionIndex + 1, total),
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md - 4),
              _ProgressSegments(
                total: total,
                answers: match.answersOf(match.currentPlayer),
                current: match.questionIndex,
              ),
              const SizedBox(height: AppSpacing.md),
              if (_limitMs != null)
                _TimerBar(controller: _timer, limitMs: _limitMs!),
              const SizedBox(height: AppSpacing.lg),
              _QuestionCard(question: q),
              const SizedBox(height: AppSpacing.lg - 4),
              if (q.question.isEstimate)
                _estimateBlock(q, answer, textTheme)
              else
                for (var i = 0; i < q.shownAnswers.length; i++) ...[
                  AnswerTile(
                    key: ValueKey('answer-$i'),
                    text: q.shownAnswers[i],
                    state: _tileState(i, q, answer?.chosenIndex),
                    onTap: answered ? null : () => _choose(i),
                  ),
                  const SizedBox(height: AppSpacing.sm + 2),
                ],
              if (answered &&
                  !q.question.isEstimate &&
                  answer.chosenIndex == null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    S.timeUp,
                    style: textTheme.titleSmall?.copyWith(
                      color: AppColors.coral,
                    ),
                  ),
                ),
              if (answered && explanation != null && explanation.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(explanation, style: textTheme.bodySmall),
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: AnimatedOpacity(
              opacity: answered ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: PrimaryButton(
                label: isLast && match.currentPlayer == match.starter
                    ? S.toResult
                    : S.next,
                onPressed: answered
                    ? () =>
                          ref.read(localMatchControllerProvider.notifier).next()
                    : null,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({required this.question});

  final PlayerQuestion question;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final card = Container(
      padding: const EdgeInsets.all(AppSpacing.lg - 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: question.isJoker ? AppColors.gold : AppColors.surface,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (question.isJoker) ...[
            const JokerBadge(showDoublePoints: true),
            const SizedBox(height: AppSpacing.md - 4),
          ] else ...[
            Text(question.categoryName, style: textTheme.labelMedium),
            const SizedBox(height: AppSpacing.sm),
          ],
          Text(question.question.text, style: textTheme.titleLarge),
        ],
      ),
    );
    if (!question.isJoker) return card;
    // The Gegnerfrage flips in (mockup "Animationen").
    return TweenAnimationBuilder<double>(
      key: ValueKey(question.question.id),
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0015)
          ..rotateY(t * 1.4),
        child: Opacity(opacity: (1 - t).clamp(0, 1), child: child),
      ),
      child: card,
    );
  }
}

class _ProgressSegments extends StatelessWidget {
  const _ProgressSegments({
    required this.total,
    required this.answers,
    required this.current,
  });

  final int total;
  final List<AnsweredQuestion> answers;
  final int current;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 6,
              decoration: BoxDecoration(
                color: i < answers.length
                    ? (answers[i].isCorrect
                          ? AppColors.turquoise
                          : AppColors.coral)
                    : i == current
                    ? AppColors.gold
                    : AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          if (i < total - 1) const SizedBox(width: AppSpacing.xs + 2),
        ],
      ],
    );
  }
}

class _TimerBar extends StatelessWidget {
  const _TimerBar({required this.controller, required this.limitMs});

  final AnimationController controller;
  final int limitMs;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final left = 1 - controller.value;
        final seconds = (left * limitMs / 1000).ceil();
        final color = left < 0.25 ? AppColors.coral : AppColors.gold;
        return Semantics(
          label: S.timerLabel(seconds),
          child: Row(
            children: [
              Icon(Icons.timer_outlined, size: 18, color: color),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: left,
                    minHeight: 8,
                    color: color,
                    backgroundColor: AppColors.surfaceHigh,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                width: 28,
                child: Text(
                  '$seconds',
                  textAlign: TextAlign.right,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(color: color),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
