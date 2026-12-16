import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/models/category.dart';
import 'package:quizzy/data/models/player.dart';
import 'package:quizzy/data/models/question.dart';
import 'package:quizzy/domain/match/match_engine.dart';
import 'package:quizzy/domain/match/match_state.dart';
import 'package:quizzy/domain/pool/question_pool.dart';

import '../../helpers/fixtures.dart';

const _players = [
  Player(id: 'a', name: 'Dominik'),
  Player(id: 'b', name: 'Lena'),
];

/// Quiz questions plus Schätzfragen, all with the correct value 3,7.
QuestionPool _pool() => QuestionPool.fromSets([
  questionSet('s', [
    Category(
      id: 'mix',
      name: 'Mix',
      icon: 'quiz',
      questions: [
        for (var i = 0; i < 10; i++) question('quiz$i'),
        for (var i = 0; i < 6; i++)
          Question(
            id: 'est$i',
            text: 'Schätzung $i?',
            answers: const ['3,7'],
            unit: 'Mio.',
          ),
      ],
    ),
  ]),
], includeEstimates: true);

void main() {
  test('Schätzfragen am lokalen Gerät: näher dran gewinnt den Punkt', () {
    final engine = MatchEngine(random: Random(11));
    var s = engine.start(players: _players, pool: _pool());
    s = engine.chooseCategory(s, s.categoryOptions.first.id);
    s = engine.chooseJoker(s, s.jokerOptions[s.currentPlayer]!.first.id);
    s = engine.confirmHandover(s);
    s = engine.chooseJoker(s, s.jokerOptions[s.currentPlayer]!.first.id);
    expect(s.phase, MatchPhase.answering);

    var guard = 0;
    while (s.phase != MatchPhase.result && guard++ < 200) {
      switch (s.phase) {
        case MatchPhase.answering:
          final q = s.currentQuestion!;
          if (q.question.isEstimate) {
            // Player 0 is off by 0,2, player 1 by 0,1: player 1 is closer.
            final guess = s.currentPlayer == 0 ? 3.5 : 3.6;
            s = engine.answer(s, chosenIndex: null, timeMs: 1000, guess: guess);
          } else {
            s = engine.answer(s, chosenIndex: 0, timeMs: 1000);
          }
          s = engine.next(s);
        case MatchPhase.handover:
          s = engine.confirmHandover(s);
        default:
          fail('unexpected phase ${s.phase}');
      }
    }
    expect(s.phase, MatchPhase.result);

    final estimates = [
      for (var i = 0; i < s.answersOf(0).length; i++)
        if (s.answersOf(0)[i].isEstimate) i,
    ];
    // Seeded, so the match always contains Schätzfragen.
    expect(estimates, isNotEmpty);
    for (final i in estimates) {
      expect(s.answersOf(0)[i].estimateWon, isFalse, reason: 'question $i');
      expect(s.answersOf(1)[i].estimateWon, isTrue, reason: 'question $i');
    }
    // Only the shared questions can be estimates, never the Gegnerfrage.
    expect(s.answersOf(0).last.isEstimate, isFalse);
  });
}
