import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/estimate_block.dart';
import '../../core/widgets/answer_tile.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/primary_button.dart';
import '../../domain/solo/solo_engine.dart';
import 'solo_controller.dart';
import 'solo_setup_screen.dart';

/// One run after another. Blitz runs on a 60 second clock that pauses while
/// the app is in the background; Survival ends at the first wrong answer.
class SoloGameScreen extends ConsumerStatefulWidget {
  const SoloGameScreen({super.key});

  @override
  ConsumerState<SoloGameScreen> createState() => _SoloGameScreenState();
}

class _SoloGameScreenState extends ConsumerState<SoloGameScreen> {
  /// Runs while the app is in the foreground; measures the run and the
  /// answer times.
  final Stopwatch _clock = Stopwatch();
  late final AppLifecycleListener _lifecycle;
  Timer? _ticker;
  Timer? _autoNext;
  int _questionStartMs = 0;

  @override
  void initState() {
    super.initState();
    _clock.start();
    _lifecycle = AppLifecycleListener(
      onHide: _clock.stop,
      onShow: _clock.start,
    );
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _autoNext?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  SoloState? get _run => ref.read(soloControllerProvider)?.run;

  int get _remainingMs =>
      (SoloRules.blitzSeconds * 1000 - _clock.elapsedMilliseconds).clamp(
        0,
        SoloRules.blitzSeconds * 1000,
      );

  void _tick() {
    final s = _run;
    if (s == null || s.finished) return;
    if (s.mode == RunRule.blitz && _remainingMs == 0) {
      ref.read(soloControllerProvider.notifier).timeUp();
      return;
    }
    if (mounted) setState(() {});
  }

  /// Schätzfrage: the typed number, answered at once.
  void _submitEstimate(double guess) {
    final s = _run;
    if (s == null || s.finished || s.currentAnswer != null) return;
    final timeMs = _clock.elapsedMilliseconds - _questionStartMs;
    ref
        .read(soloControllerProvider.notifier)
        .answer(null, timeMs, guess: guess);
    if (_advancesAutomatically(s.mode, _run)) {
      _autoNext?.cancel();
      _autoNext = Timer(const Duration(milliseconds: 450), () {
        if (mounted) _next();
      });
    }
  }

  void _choose(int index) {
    final s = _run;
    if (s == null || s.finished || s.currentAnswer != null) return;
    final timeMs = _clock.elapsedMilliseconds - _questionStartMs;
    ref.read(soloControllerProvider.notifier).answer(index, timeMs);
    if (_advancesAutomatically(s.mode, _run)) {
      _autoNext?.cancel();
      _autoNext = Timer(const Duration(milliseconds: 450), () {
        if (mounted) _next();
      });
    }
  }

  /// Blitz moves on by itself, Survival after a correct answer.
  bool _advancesAutomatically(RunRule mode, SoloState? s) {
    if (s == null) return false;
    return mode == RunRule.blitz ||
        (mode == RunRule.survival && s.currentAnswer?.isCorrect == true);
  }

  void _next() {
    _autoNext?.cancel();
    ref.read(soloControllerProvider.notifier).next();
    _questionStartMs = _clock.elapsedMilliseconds;
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(soloControllerProvider);
    final s = session?.run;

    ref.listen<SoloSession?>(soloControllerProvider, (prev, next) {
      if (next == null || next.runs.isEmpty) return;
      if (!next.runDone || prev?.runDone == true) return;
      context.go(next.allDone ? '/play/solo/result' : '/play/solo/handover');
    });

    if (session == null || s == null) {
      return Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => context.go('/'),
            child: const Text(S.backToHome),
          ),
        ),
      );
    }
    final q = s.current;
    if (q == null || s.finished) return const Scaffold();

    final answer = s.currentAnswer;
    final answered = answer != null;
    final autoNext = _advancesAutomatically(s.mode, s);
    final isLast = s.mode == RunRule.classic && s.index == s.deck.length - 1;
    final textTheme = Theme.of(context).textTheme;
    final correctCount = s.answers.where((a) => a.isCorrect).length;
    final points = SoloScoring.score(s.mode, s.answers).points;
    final title = session.isSolo
        ? ruleTitle(s.mode)
        : '${session.currentName} · ${ruleTitle(s.mode)}';
    final explanation = q.question.explanation;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmAbort();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          leading: IconButton(
            tooltip: S.abortConfirm,
            icon: const Icon(Icons.close),
            onPressed: _confirmAbort,
          ),
        ),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    _StatusRow(
                      mode: s.mode,
                      index: s.index,
                      total: s.deck.length,
                      correct: correctCount,
                      points: points,
                      remainingMs: _remainingMs,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(q.categoryName, style: textTheme.labelMedium),
                          const SizedBox(height: AppSpacing.sm),
                          Text(q.question.text, style: textTheme.titleLarge),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg - 4),
                    if (q.question.isEstimate)
                      if (answered)
                        EstimateVerdict(
                          unit: q.question.unit ?? '',
                          guess: answer.guess,
                          correct: q.shownAnswers.first,
                          won: answer.estimateWon,
                          waitingText: '',
                        )
                      else
                        EstimateInput(
                          unit: q.question.unit ?? '',
                          onSubmit: _submitEstimate,
                        )
                    else
                      for (var i = 0; i < q.shownAnswers.length; i++) ...[
                        AnswerTile(
                          key: ValueKey('answer-$i'),
                          text: q.shownAnswers[i],
                          state: _tileState(
                            i,
                            q.correctIndex,
                            answer?.chosenIndex,
                          ),
                          onTap: answered ? null : () => _choose(i),
                        ),
                        const SizedBox(height: AppSpacing.sm + 2),
                      ],
                    if (answered &&
                        explanation != null &&
                        explanation.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Text(explanation, style: textTheme.bodySmall),
                      ),
                  ],
                ),
              ),
              if (!autoNext)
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
                        label: isLast ? S.toResult : S.next,
                        onPressed: answered ? _next : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  AnswerTileState _tileState(int index, int correctIndex, int? chosen) {
    if (chosen == null) return AnswerTileState.idle;
    if (index == chosen) {
      return chosen == correctIndex
          ? AnswerTileState.correct
          : AnswerTileState.wrong;
    }
    if (index == correctIndex) return AnswerTileState.revealedCorrect;
    return AnswerTileState.idle;
  }

  Future<void> _confirmAbort() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(S.abortTitle),
        content: const Text(S.abortText),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(S.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(S.abortConfirm),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      ref.read(soloControllerProvider.notifier).abort();
      context.go('/');
    }
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.mode,
    required this.index,
    required this.total,
    required this.correct,
    required this.points,
    required this.remainingMs,
  });

  final RunRule mode;
  final int index;
  final int total;
  final int correct;
  final int points;
  final int remainingMs;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return switch (mode) {
      RunRule.classic => Row(
        children: [
          Text(S.soloCorrectCount(correct), style: textTheme.titleMedium),
          const Spacer(),
          Text(
            S.questionProgress(index + 1, total),
            style: textTheme.bodySmall,
          ),
        ],
      ),
      RunRule.survival => Row(
        children: [Text(S.soloStreak(correct), style: textTheme.titleMedium)],
      ),
      RunRule.blitz => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(S.soloBlitzPoints(points), style: textTheme.titleMedium),
              const Spacer(),
              Text(
                '${(remainingMs / 1000).ceil()} s',
                style: textTheme.titleLarge?.copyWith(
                  color: remainingMs <= 10000
                      ? AppColors.coral
                      : AppColors.gold,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          LinearProgressIndicator(
            value: remainingMs / (SoloRules.blitzSeconds * 1000),
            color: AppColors.gold,
          ),
        ],
      ),
    };
  }
}
