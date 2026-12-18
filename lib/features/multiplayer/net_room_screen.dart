import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../core/utils/estimate_format.dart';
import '../../core/widgets/answer_tile.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/joker_badge.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../domain/match/match_config.dart';
import '../../domain/match/scoring.dart';
import 'multiplayer_controller.dart';

/// Index access that returns `null` instead of throwing.
extension _SafeIndex<T> on List<T> {
  T? maybeAt(int index) => index >= 0 && index < length ? this[index] : null;
}

/// One networked match from the lobby to the result. The screen shows the
/// view of the current [NetPhase].
class NetRoomScreen extends ConsumerWidget {
  const NetRoomScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(netControllerProvider);
    final leaving = state.phase == NetPhase.idle;
    if (leaving) {
      return Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => context.go('/play'),
            child: const Text(S.backToHome),
          ),
        ),
      );
    }

    final Widget body = switch (state.phase) {
      NetPhase.idle => const SizedBox.shrink(),
      NetPhase.connecting => const _WaitView(text: S.netConnecting),
      NetPhase.lobby => const _LobbyView(),
      NetPhase.chooseCategory => const _CategoryView(),
      NetPhase.waitCategory => _WaitView(
        text: S.netWaitCategory(state.chooserName),
      ),
      NetPhase.loading => const _WaitView(text: S.netLoading),
      NetPhase.joker => const _JokerView(),
      NetPhase.waitJoker => const _WaitView(text: S.netWaitJoker),
      NetPhase.playing => _QuestionView(
        key: ValueKey('question-${state.questionIndex}'),
      ),
      NetPhase.waitResults => _WaitView(
        text: S.netWaitOthers,
        counts: state.progress,
      ),
      NetPhase.roundEnd => const _RoundEndView(),
      NetPhase.finished => const _ResultView(),
      NetPhase.aborted => _AbortedView(message: state.error),
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave(context, ref);
      },
      child: _ForegroundWatcher(
        child: Scaffold(
          appBar: AppBar(
            title: Text(_title(state)),
            leading: IconButton(
              tooltip: S.netLeave,
              icon: const Icon(Icons.close),
              onPressed: () => _confirmLeave(context, ref),
            ),
          ),
          body: SafeArea(
            child: Column(
              children: [
                if (state.reconnecting)
                  Container(
                    width: double.infinity,
                    color: AppColors.surfaceHigh,
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: const Text(
                      S.netRejoining,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.gold),
                    ),
                  ),
                for (final player in state.overdue)
                  _OverdueCard(player: player),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOutCubic,
                    child: KeyedSubtree(
                      key: ValueKey(state.phase),
                      child: body,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _title(NetState state) {
    final inRound =
        state.rounds > 1 &&
        const {
          NetPhase.chooseCategory,
          NetPhase.waitCategory,
          NetPhase.joker,
          NetPhase.waitJoker,
          NetPhase.playing,
          NetPhase.waitResults,
          NetPhase.roundEnd,
        }.contains(state.phase);
    if (inRound) return S.netRoundOf(state.round, state.rounds);
    return switch (state.phase) {
      NetPhase.lobby =>
        state.rule == NetRule.classic ? S.netTitleLobby : state.rule.label,
      NetPhase.chooseCategory => S.titleLocalCategory,
      NetPhase.joker || NetPhase.waitJoker => S.titleLocalJoker,
      NetPhase.playing => S.titleLocalQuestion,
      NetPhase.roundEnd => S.netRoundEnded,
      NetPhase.finished => S.titleResult,
      _ => state.rule == NetRule.classic ? state.mode.label : state.rule.label,
    };
  }

  Future<void> _confirmLeave(BuildContext context, WidgetRef ref) async {
    final state = ref.read(netControllerProvider);
    if (state.phase == NetPhase.finished || state.phase == NetPhase.aborted) {
      ref.read(netControllerProvider.notifier).leave();
      if (context.mounted) context.go('/play');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(S.abortTitle),
        content: const Text(S.netLeaveText),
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
    if (ok == true && context.mounted) {
      ref.read(netControllerProvider.notifier).leave();
      context.go('/play');
    }
  }
}

class _WaitView extends StatelessWidget {
  const _WaitView({required this.text, this.counts = const []});

  final String text;
  final List<int> counts;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: AppColors.gold),
            const SizedBox(height: AppSpacing.lg),
            Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (counts.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                S.netProgress(counts.join(' · ')),
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.textMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LobbyView extends ConsumerWidget {
  const _LobbyView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(netControllerProvider);
    final mode = state.mode;
    final count = state.players.length;
    final startable =
        count >= state.rule.minSeats(mode) &&
        count <= state.rule.maxSeats(mode);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        const SectionHeader(S.netPlayers),
        for (var i = 0; i < state.players.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: AppCard(
              child: Row(
                children: [
                  Expanded(child: Text(state.players[i].name)),
                  if (i == 0) const Text(S.netHostBadge),
                  if (state.players[i].id == state.selfId)
                    const Padding(
                      padding: EdgeInsets.only(left: AppSpacing.sm),
                      child: Text(S.netYou),
                    ),
                ],
              ),
            ),
          ),
        if (state.isHost && state.webUrl.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(S.netWebTitle),
          AppCard(
            child: Column(
              children: [
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: QrImageView(data: state.webUrl, size: 200),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  S.netWebHint,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.textMuted),
                ),
                const SizedBox(height: AppSpacing.md),
                _RevealAddress(lines: [state.webUrl]),
              ],
            ),
          ),
        ],
        if (state.isHost && state.addresses.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(S.netAddressesTitle),
          _RevealAddress(
            lines: [for (final a in state.addresses) '$a:${state.port}'],
            hint: S.netAddressHint,
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        if (state.isHost)
          PrimaryButton(
            label: S.netStart,
            icon: Icons.play_arrow,
            onPressed: startable
                ? () => ref.read(netControllerProvider.notifier).startMatch()
                : null,
          )
        else
          const _WaitInline(text: S.netWaitHost),
        if (state.isHost && !startable) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            mode == NetMode.duel ? S.netNeedDuel : S.netNeedParty,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.textMuted),
          ),
        ],
        if (state.error.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            state.error,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.coral),
          ),
        ],
      ],
    );
  }
}

/// Hides IP addresses behind a button, so they are not shown on screen by default.
class _RevealAddress extends StatefulWidget {
  const _RevealAddress({required this.lines, this.hint});

  final List<String> lines;
  final String? hint;

  @override
  State<_RevealAddress> createState() => _RevealAddressState();
}

class _RevealAddressState extends State<_RevealAddress> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    if (!_shown) {
      return SecondaryButton(
        label: S.netShowIp,
        icon: Icons.visibility_outlined,
        onPressed: () => setState(() => _shown = true),
      );
    }
    final hint = widget.hint;
    return Column(
      children: [
        for (final line in widget.lines)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: SelectableText(
              line,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        if (hint != null)
          Text(
            hint,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.textMuted),
          ),
        const SizedBox(height: AppSpacing.sm),
        TextButton(
          onPressed: () => setState(() => _shown = false),
          child: const Text(S.netHideIp),
        ),
      ],
    );
  }
}

class _WaitInline extends StatelessWidget {
  const _WaitInline({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyLarge
            ?.copyWith(color: AppColors.textMuted),
      ),
    );
  }
}

class _CategoryView extends ConsumerWidget {
  const _CategoryView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(netControllerProvider);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        const SectionHeader(S.netChooseCategory),
        for (final option in state.categoryOptions)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: AppCard(
              onTap: () => ref
                  .read(netControllerProvider.notifier)
                  .pickCategory(option.id),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      option.name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  Text(
                    S.netQuestionCount(option.count),
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _JokerView extends ConsumerWidget {
  const _JokerView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(netControllerProvider);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Text(
          S.netJokerFor(state.targetName),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          S.netJokerHint(const MatchConfig().pointsPerJoker),
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.textMuted),
        ),
        const SizedBox(height: AppSpacing.lg),
        for (final option in state.jokerOptions)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: AppCard(
              borderColor: AppColors.gold,
              onTap: () => ref
                  .read(netControllerProvider.notifier)
                  .pickJoker(option.key),
              child: Row(
                children: [
                  const JokerBadge(),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: Text(option.text)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// One question with a timer. The state is created new for each question.
class _QuestionView extends ConsumerStatefulWidget {
  const _QuestionView({super.key});

  @override
  ConsumerState<_QuestionView> createState() => _QuestionViewState();
}

class _QuestionViewState extends ConsumerState<_QuestionView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _timer;
  final Stopwatch _watch = Stopwatch();
  final TextEditingController _guessText = TextEditingController();
  // Wetteinsatz: the bet per question index, set before the question shows.
  final Map<int, int> _bets = {};
  int get _limitSeconds => ref.read(netControllerProvider).limitSeconds;

  @override
  void initState() {
    super.initState();
    _timer =
        AnimationController(
          vsync: this,
          duration: Duration(seconds: _limitSeconds),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) _timeUp();
        });
    _timer.forward();
    _watch.start();
  }

  @override
  void dispose() {
    _timer.dispose();
    _guessText.dispose();
    super.dispose();
  }

  /// Schätzfrage: sends the typed number. Anything that is not a number is
  /// ignored, the timer keeps running.
  void _submitEstimate() {
    final state = ref.read(netControllerProvider);
    if (state.answered) return;
    final value = double.tryParse(_guessText.text.trim().replaceAll(',', '.'));
    if (value == null || !value.isFinite) return;
    _timer.stop();
    _watch.stop();
    ref
        .read(netControllerProvider.notifier)
        .answer(
          chosen: null,
          timeMs: _watch.elapsedMilliseconds,
          value: value,
          bet: _bet(state),
        );
  }

  void _timeUp() {
    if (!mounted) return;
    final state = ref.read(netControllerProvider);
    if (state.answered) return;
    ref
        .read(netControllerProvider.notifier)
        .answer(chosen: null, timeMs: _limitSeconds * 1000, bet: _bet(state));
  }

  void _choose(int index) {
    final state = ref.read(netControllerProvider);
    if (state.answered) return;
    _timer.stop();
    _watch.stop();
    ref
        .read(netControllerProvider.notifier)
        .answer(
          chosen: index,
          timeMs: _watch.elapsedMilliseconds,
          bet: _bet(state),
        );
  }

  /// The bet of the current question; 1 if the player did not set one.
  int _bet(NetState state) => _bets[state.questionIndex] ?? 1;

  AnswerTileState _tileState(NetState state, int index) {
    final correct = state.correctIndex;
    final chosen = state.chosen;
    if (correct == null) {
      return state.answered && chosen == index
          ? AnswerTileState.selected
          : AnswerTileState.idle;
    }
    if (index == correct) {
      return chosen == index
          ? AnswerTileState.correct
          : AnswerTileState.revealedCorrect;
    }
    return chosen == index ? AnswerTileState.wrong : AnswerTileState.idle;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(netControllerProvider);
    final question = state.questions.maybeAt(state.questionIndex);
    if (question == null) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;
    final done = state.correctIndex != null;
    if (state.rule == NetRule.bet &&
        !_bets.containsKey(state.questionIndex) &&
        !state.answered) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(S.betTitle, style: textTheme.headlineMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(S.betText, style: textTheme.bodySmall),
          const SizedBox(height: AppSpacing.lg),
          for (var bet = 1; bet <= MatchConfig.maxBet; bet++) ...[
            SecondaryButton(
              label: '$bet ${bet == 1 ? 'Punkt' : 'Punkte'}',
              onPressed: () => setState(() => _bets[state.questionIndex] = bet),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                S.netQuestionProgress(
                  state.questionIndex + 1,
                  state.questions.length,
                ),
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ),
            if (question.joker) const JokerBadge(showDoublePoints: true),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        AnimatedBuilder(
          animation: _timer,
          builder: (context, _) => LinearProgressIndicator(
            value: 1 - _timer.value,
            color: AppColors.gold,
            backgroundColor: AppColors.surfaceHigh,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(question.category, style: textTheme.labelLarge),
        const SizedBox(height: AppSpacing.xs),
        Text(question.text, style: textTheme.titleLarge),
        const SizedBox(height: AppSpacing.lg),
        if (question.estimate)
          _estimateBlock(state, question, textTheme)
        else
          for (var i = 0; i < question.answers.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: AnswerTile(
                text: question.answers[i],
                state: _tileState(state, i),
                onTap: state.answered ? null : () => _choose(i),
              ),
            ),
        if (!state.answered && !question.estimate) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            S.netTimeHint,
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
          ),
        ] else if (!done) ...[
          const SizedBox(height: AppSpacing.md),
          const Center(child: CircularProgressIndicator(color: AppColors.gold)),
        ] else ...[
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: S.netNext,
            icon: Icons.arrow_forward,
            onPressed: () =>
                ref.read(netControllerProvider.notifier).nextQuestion(),
          ),
        ],
      ],
    );
  }

  Widget _estimateBlock(
    NetState state,
    NetQuestion question,
    TextTheme textTheme,
  ) {
    if (state.answered) {
      return _estimateVerdict(state, question, textTheme);
    }
    return Column(
      children: [
        TextField(
          controller: _guessText,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textAlign: TextAlign.center,
          style: textTheme.headlineMedium?.copyWith(color: AppColors.gold),
          decoration: InputDecoration(suffixText: question.unit),
          onSubmitted: (_) => _submitEstimate(),
        ),
        const SizedBox(height: AppSpacing.md),
        PrimaryButton(
          label: S.netEstimateSubmit,
          icon: Icons.check,
          onPressed: _submitEstimate,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          S.netEstimateRule,
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
        ),
      ],
    );
  }

  Widget _estimateVerdict(
    NetState state,
    NetQuestion question,
    TextTheme textTheme,
  ) {
    final unit = question.unit ?? '';
    final guess = state.guess;
    final correct = state.correctValue;
    final result = state.estimateResult;
    final own = state.players.indexWhere((p) => p.id == state.selfId);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            guess == null
                ? S.netEstimateNoAnswer
                : S.netEstimateYours(formatEstimate(guess), unit),
            style: textTheme.titleMedium,
          ),
          if (correct != null)
            Text(
              S.netEstimateCorrect(formatEstimate(correct), unit),
              style: textTheme.titleMedium?.copyWith(color: AppColors.gold),
            ),
          const SizedBox(height: AppSpacing.sm),
          if (result == null)
            Text(
              S.netEstimateWaiting,
              style: textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
            )
          else ...[
            Text(
              own >= 0 && result.won[own]
                  ? S.netEstimateWon
                  : S.netEstimateLost,
              style: textTheme.titleSmall,
            ),
            for (var i = 0; i < state.players.length; i++)
              if (i < result.guesses.length && i != own)
                Text(
                  S.netEstimateOther(
                    state.players[i].name,
                    result.guesses[i] == null
                        ? S.netEstimateNoAnswer
                        : '${formatEstimate(result.guesses[i]!)} $unit',
                  ),
                  style: textTheme.bodySmall,
                ),
          ],
        ],
      ),
    );
  }
}

/// Standings after a tournament round. The host starts the next round.
class _RoundEndView extends ConsumerWidget {
  const _RoundEndView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(netControllerProvider);
    final textTheme = Theme.of(context).textTheme;
    final ranked = [...state.roundStandings]
      ..sort((a, b) => b.points.compareTo(a.points));
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: ListView(
        children: [
          Text(
            S.netRoundDone(state.round, state.rounds),
            style: textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.lg),
          for (var i = 0; i < ranked.length; i++)
            AppCard(
              child: Row(
                children: [
                  Text('${i + 1}.', style: textTheme.titleMedium),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(ranked[i].name, style: textTheme.titleMedium),
                  ),
                  Text(
                    S.netPoints(ranked[i].points),
                    style: textTheme.titleMedium?.copyWith(
                      color: AppColors.gold,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.lg),
          if (state.isHost)
            PrimaryButton(
              label: S.netNextRound,
              onPressed: () =>
                  ref.read(netControllerProvider.notifier).continueTournament(),
            )
          else
            Text(
              S.netWaitHostNext,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
            ),
        ],
      ),
    );
  }
}

class _ResultView extends ConsumerWidget {
  const _ResultView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(netControllerProvider);
    final textTheme = Theme.of(context).textTheme;
    final names = [for (final p in state.players) p.name];
    final winner = state.winner;
    final title = winner == null
        ? S.netDraw
        : S.netWinner(names.maybeAt(winner) ?? '');
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Text(title, style: textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.lg),
        for (final seat in state.ranking)
          if (seat < state.scores.length)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: AppCard(
                child: _ScoreLine(
                  name: names.maybeAt(seat) ?? '',
                  score: state.scores[seat],
                  place: state.ranking.indexOf(seat) + 1,
                ),
              ),
            ),
        const SizedBox(height: AppSpacing.md),
        SecondaryButton(
          label: S.netShowQuestions,
          onPressed: () => _showQuestions(context, ref),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (state.isHost) ...[
          PrimaryButton(
            label: S.netRematch,
            icon: Icons.replay,
            onPressed: () => ref.read(netControllerProvider.notifier).rematch(),
          ),
          const SizedBox(height: AppSpacing.sm),
        ] else ...[
          Text(
            S.netWaitHostRematch,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.textMuted),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        SecondaryButton(
          label: S.netBackToHome,
          onPressed: () {
            ref.read(netControllerProvider.notifier).leave();
            context.go('/');
          },
        ),
      ],
    );
  }

  void _showQuestions(BuildContext context, WidgetRef ref) {
    final state = ref.read(netControllerProvider);
    final names = [for (final p in state.players) p.name];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            for (var seat = 0; seat < state.answers.length; seat++) ...[
              SectionHeader(names.maybeAt(seat) ?? ''),
              for (final a in state.answers[seat])
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (a.isJoker) const JokerBadge(showDoublePoints: true),
                        Text(a.questionText),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          a.chosenIndex == null
                              ? S.netNoAnswer
                              : S.netYourAnswer(a.shownAnswers[a.chosenIndex!]),
                          style: TextStyle(
                            color: a.isCorrect
                                ? AppColors.turquoise
                                : AppColors.coral,
                          ),
                        ),
                        if (!a.isCorrect)
                          Text(
                            S.netRightAnswer(a.shownAnswers[a.correctIndex]),
                            style: const TextStyle(color: AppColors.turquoise),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ScoreLine extends StatelessWidget {
  const _ScoreLine({
    required this.name,
    required this.score,
    required this.place,
  });

  final String name;
  final PlayerScore score;
  final int place;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Text('$place.', style: textTheme.titleLarge),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: textTheme.titleMedium),
              Text(
                S.netScoreDetail(score.correct, score.wrong),
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        Text(
          S.netPoints(score.points),
          style: textTheme.titleLarge?.copyWith(color: AppColors.gold),
        ),
      ],
    );
  }
}

class _AbortedView extends StatelessWidget {
  const _AbortedView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message.isEmpty ? S.netErrorLost : message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: S.netBackToHome,
              onPressed: () => context.go('/play'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tells the controller when the app comes back to the foreground, so a
/// player reconnects at once (phones often cut the connection while locked).
class _ForegroundWatcher extends ConsumerStatefulWidget {
  const _ForegroundWatcher({required this.child});

  final Widget child;

  @override
  ConsumerState<_ForegroundWatcher> createState() => _ForegroundWatcherState();
}

class _ForegroundWatcherState extends ConsumerState<_ForegroundWatcher> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(
      onResume: () => ref.read(netControllerProvider.notifier).onAppResumed(),
    );
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Host only: a player has been offline for longer than the grace time.
class _OverdueCard extends ConsumerWidget {
  const _OverdueCard({required this.player});

  final NetOverdue player;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(netControllerProvider.notifier);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        0,
      ),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              S.netOverdueTitle(player.name),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              player.canContinue ? S.netOverdueText : S.netOverdueNoContinue,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SecondaryButton(
              label: S.netWaitLonger,
              onPressed: () => controller.waitLonger(player.id),
            ),
            if (player.canContinue) ...[
              const SizedBox(height: AppSpacing.sm),
              PrimaryButton(
                label: S.netContinueWithout(player.name),
                onPressed: () => controller.continueWithout(player.id),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
