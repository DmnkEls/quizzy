import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../domain/match/match_state.dart';
import 'bet_view.dart';
import 'category_view.dart';
import 'handover_view.dart';
import 'joker_view.dart';
import 'local_match_controller.dart';
import 'question_view.dart';

/// Hosts all phases of a local match and switches between them with a
/// short fade/slide (tasks 2.6–2.9).
class LocalGameScreen extends ConsumerWidget {
  const LocalGameScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final match = ref.watch(localMatchControllerProvider);

    ref.listen<MatchState?>(localMatchControllerProvider, (prev, next) {
      if (next?.phase == MatchPhase.result &&
          prev?.phase != MatchPhase.result) {
        context.go('/play/result');
      }
    });

    if (match?.phase == MatchPhase.result) return const Scaffold();
    if (match == null) {
      return Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => context.go('/'),
            child: const Text(S.backToHome),
          ),
        ),
      );
    }

    final Widget body = switch (match.phase) {
      MatchPhase.categoryPick => CategoryView(match: match),
      MatchPhase.jokerPick => JokerView(match: match),
      MatchPhase.handover => HandoverView(match: match),
      MatchPhase.answering =>
        match.config.betting && match.currentBet == null
            ? BetView(match: match)
            : QuestionView(match: match),
      MatchPhase.result => const SizedBox.shrink(),
    };
    final title = switch (match.phase) {
      MatchPhase.categoryPick => S.titleLocalCategory,
      MatchPhase.jokerPick => S.titleLocalJoker,
      MatchPhase.handover => S.titleLocalHandover,
      MatchPhase.answering =>
        match.config.betting && match.currentBet == null
            ? S.titleLocalBet
            : S.titleLocalQuestion,
      MatchPhase.result => S.titleResult,
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmAbort(context, ref);
      },
      child: Scaffold(
        appBar: match.phase == MatchPhase.handover
            ? null
            : AppBar(
                title: Text(title),
                leading: IconButton(
                  tooltip: S.abortConfirm,
                  icon: const Icon(Icons.close),
                  onPressed: () => _confirmAbort(context, ref),
                ),
              ),
        body: SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0.06, 0),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: KeyedSubtree(
              key: ValueKey(
                '${match.phase}-${match.currentPlayer}'
                '${match.config.betting ? '-${match.questionIndex}-${match.currentBet}' : ''}',
              ),
              child: body,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmAbort(BuildContext context, WidgetRef ref) async {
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
    if (ok == true && context.mounted) {
      ref.read(localMatchControllerProvider.notifier).abort();
      context.go('/');
    }
  }
}
