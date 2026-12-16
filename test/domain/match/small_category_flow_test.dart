import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/models/player.dart';
import 'package:quizzy/domain/match/match_engine.dart';
import 'package:quizzy/domain/match/match_state.dart';
import 'package:quizzy/domain/pool/question_pool.dart';

import '../../helpers/fixtures.dart';

void main() {
  const players = [Player(id: 'a', name: 'Anna'), Player(id: 'b', name: 'Ben')];

  test('kleine Kategorie: beide Spieler bekommen dieselbe Gegnerfrage-Auswahl '
      'und das Match endet nach allen Antworten', () {
    // 5 questions: exactly the 4 shared ones plus one joker question.
    final pool = QuestionPool([
      PoolCategory(
        id: 'klein',
        name: 'Klein',
        icon: 'quiz',
        questions: [for (var i = 0; i < 5; i++) question('k$i')],
      ),
    ]);
    final engine = MatchEngine(random: Random(7));
    var s = engine.start(players: players, pool: pool);
    s = engine.chooseCategory(s, 'klein');

    // Both players pick from the same single remaining question.
    expect(s.jokerOptions[0], hasLength(1));
    expect(s.jokerOptions[1], s.jokerOptions[0]);

    s = engine.chooseJoker(s, s.jokerOptions[0]!.first.id);
    expect(s.phase, MatchPhase.handover);
    s = engine.confirmHandover(s);
    // Both picks are in: the player holding the phone answers first.
    s = engine.chooseJoker(s, s.jokerOptions[1]!.first.id);
    expect(s.phase, MatchPhase.answering);
    expect(s.currentPlayer, 1);

    for (var round = 0; round < 2; round++) {
      expect(s.phase, MatchPhase.answering);
      for (var q = 0; q < 5; q++) {
        expect(s.currentQuestion, isNotNull);
        s = engine.answer(s, chosenIndex: null, timeMs: 1000);
        s = engine.next(s);
      }
      if (round == 0) {
        expect(s.phase, MatchPhase.handover);
        s = engine.confirmHandover(s);
      }
    }

    expect(s.phase, MatchPhase.result);
    expect(s.answersOf(0), hasLength(5));
    expect(s.answersOf(1), hasLength(5));
  });
}
