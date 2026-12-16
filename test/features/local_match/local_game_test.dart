import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/app.dart';
import 'package:quizzy/core/router.dart';
import 'package:quizzy/core/strings.dart';
import 'package:quizzy/data/models/match_record.dart';
import 'package:quizzy/data/models/player.dart';
import 'package:quizzy/data/providers.dart';
import 'package:quizzy/domain/match/match_config.dart';
import 'package:quizzy/domain/match/match_state.dart';
import 'package:quizzy/domain/pool/question_pool.dart';
import 'package:quizzy/features/local_match/local_match_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fixtures.dart';

/// Keeps the history in memory so widget tests need no file system.
class _MemoryHistory extends HistoryNotifier {
  @override
  Future<List<MatchRecord>> build() async => [];

  @override
  Future<void> add(MatchRecord record) async {
    await future;
    state = AsyncData([record, ...state.value ?? const []]);
  }
}

QuestionPool _pool() => QuestionPool.fromSets([
  questionSet('s', [
    for (final name in ['Alpha', 'Beta', 'Gamma', 'Delta']) category(name, 12),
  ]),
]);

const _players = [Player(id: 'a', name: 'Lena'), Player(id: 'b', name: 'Tom')];

Future<ProviderContainer> _startGame(
  WidgetTester tester, {
  int? timeLimitSeconds,
  bool betting = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  final container = ProviderContainer(
    overrides: [historyProvider.overrideWith(_MemoryHistory.new)],
  );
  addTearDown(container.dispose);
  container
      .read(localMatchControllerProvider.notifier)
      .start(
        players: _players,
        pool: _pool(),
        config: MatchConfig(
          timeLimitSeconds: timeLimitSeconds,
          betting: betting,
        ),
        random: Random(7),
      );
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const QuizzyApp()),
  );
  appRouter.go('/play/local/game');
  await tester.pumpAndSettle();
  return container;
}

Future<void> _tapText(WidgetTester tester, String text) async {
  if (find.text(text).evaluate().isEmpty) {
    await tester.scrollUntilVisible(find.text(text), 100);
  }
  await tester.ensureVisible(find.text(text).first);
  await tester.tap(find.text(text).first);
  await tester.pumpAndSettle();
}

Future<void> _pickJoker(WidgetTester tester, MatchState s) async {
  final option = s.jokerOptions[s.currentPlayer]!.first;
  await _tapText(tester, option.text);
  await _tapText(tester, S.jokerConfirm);
}

Future<void> _answerAll(WidgetTester tester, ProviderContainer c) async {
  for (var i = 0; i < 5; i++) {
    final answer = find.byKey(const ValueKey('answer-0'));
    await tester.ensureVisible(answer);
    await tester.tap(answer);
    await tester.pumpAndSettle();
    final last =
        i == 4 &&
        c.read(localMatchControllerProvider)!.currentPlayer ==
            c.read(localMatchControllerProvider)!.starter;
    await _tapText(tester, last ? S.toResult : S.next);
  }
}

void main() {
  testWidgets('ganzes lokales Spiel bis zur Auswertung', (tester) async {
    final c = await _startGame(tester);
    MatchState s() => c.read(localMatchControllerProvider)!;

    expect(find.text(S.categoryTitle), findsOneWidget);
    await _tapText(tester, s().categoryOptions.first.name);

    expect(s().phase, MatchPhase.jokerPick);
    await _pickJoker(tester, s());

    expect(find.text(S.handoverTitle('Tom')), findsOneWidget);
    expect(find.text(S.jokerConfirm), findsNothing);
    await _tapText(tester, S.handoverConfirm('Tom'));

    await _pickJoker(tester, s());
    expect(s().phase, MatchPhase.answering);
    expect(s().currentPlayer, 1);
    await _answerAll(tester, c);

    await _tapText(tester, S.handoverConfirm('Lena'));
    expect(s().currentPlayer, 0);
    await _answerAll(tester, c);

    expect(find.text(S.titleResult), findsOneWidget);
    expect(find.text(S.resultRematch), findsOneWidget);
    expect(c.read(historyProvider).value, hasLength(1));

    await _tapText(tester, S.resultReview);
    expect(find.text(S.titleReview), findsOneWidget);
    expect(find.text('Lena'), findsWidgets);
  });

  testWidgets('Wetteinsatz: erst setzen, dann die Frage', (tester) async {
    final c = await _startGame(tester, betting: true);
    MatchState s() => c.read(localMatchControllerProvider)!;
    await _tapText(tester, s().categoryOptions.first.name);
    await _pickJoker(tester, s());
    await _tapText(tester, S.handoverConfirm('Tom'));
    await _pickJoker(tester, s());

    // Before the bet there is no question and no answer tile.
    expect(find.text(S.betTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('answer-0')), findsNothing);

    await _tapText(tester, S.betOption(3));
    expect(s().currentBet, 3);
    expect(find.text(S.betTitle), findsNothing);
    expect(find.byKey(const ValueKey('answer-0')), findsOneWidget);

    await _tapText(tester, s().currentQuestion!.shownAnswers.first);
    expect(s().currentAnswer!.bet, 3);
  });

  testWidgets('Zeitlimit wertet die Frage als falsch', (tester) async {
    final c = await _startGame(tester, timeLimitSeconds: 10);
    MatchState s() => c.read(localMatchControllerProvider)!;
    await _tapText(tester, s().categoryOptions.first.name);
    await _pickJoker(tester, s());
    await _tapText(tester, S.handoverConfirm('Tom'));
    await _pickJoker(tester, s());

    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();

    final answer = s().currentAnswer!;
    expect(answer.chosenIndex, isNull);
    expect(answer.timeMs, 10000);
    await tester.scrollUntilVisible(find.text(S.timeUp), 100);
    expect(find.text(S.timeUp), findsOneWidget);
  });

  testWidgets('Zurück fragt vor dem Abbrechen nach', (tester) async {
    final c = await _startGame(tester);
    await tester.tap(find.byTooltip(S.abortConfirm));
    await tester.pumpAndSettle();
    expect(find.text(S.abortTitle), findsOneWidget);

    await tester.tap(find.text(S.cancel));
    await tester.pumpAndSettle();
    expect(c.read(localMatchControllerProvider), isNotNull);

    await tester.tap(find.byTooltip(S.abortConfirm));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.abortConfirm).last);
    await tester.pumpAndSettle();
    expect(c.read(localMatchControllerProvider), isNull);
    expect(find.text(S.homePlay), findsOneWidget);
  });
}
