import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/models/answered_question.dart';
import 'package:quizzy/domain/match/match_config.dart';
import 'package:quizzy/domain/match/scoring.dart';
import 'package:quizzy/domain/net_match/net_draw.dart';
import 'package:quizzy/domain/pool/question_pool.dart';

import '../../helpers/fixtures.dart';

PoolCategory _pool(int count) {
  final cat = category('Geo', count);
  return PoolCategory(
    id: 'geo',
    name: cat.name,
    icon: cat.icon,
    questions: cat.questions,
  );
}

void main() {
  const config = MatchConfig();

  test('Ziehung: 4 gemeinsame Fragen und je 4 Gegnerfragen ohne Doppelte', () {
    final draft = NetDraw.draw(
      category: _pool(15),
      playerIds: const ['a', 'b', 'c'],
      config: config,
      random: Random(1),
    );
    expect(draft.shared.length, 4);
    for (final id in ['a', 'b', 'c']) {
      final options = draft.options[id]!;
      expect(options.length, 4);
      expect(options.map((q) => q.id).toSet().length, 4);
      expect(draft.shared.any((q) => options.contains(q)), isFalse);
    }
  });

  test('kleine Kategorie: es gibt trotzdem Gegnerfragen', () {
    final draft = NetDraw.draw(
      category: _pool(5),
      playerIds: const ['a', 'b'],
      config: config,
      random: Random(2),
    );
    expect(draft.shared.length, 4);
    expect(draft.options['a']!.length, 1);
    expect(draft.options['b']!.length, 1);
  });

  test('Gegnerfrage: jede Wahl geht an den nächsten Spieler der Reihe', () {
    final picks = {
      'a': question('a1'),
      'b': question('b1'),
      'c': question('c1'),
    };
    final jokers = NetDraw.assignJokers(const ['a', 'b', 'c'], picks);
    expect(jokers['b'], picks['a']);
    expect(jokers['c'], picks['b']);
    expect(jokers['a'], picks['c']);
  });

  test('Zwei Spieler: jeder bekommt die Frage des anderen', () {
    final picks = {'a': question('a1'), 'b': question('b1')};
    final jokers = NetDraw.assignJokers(const ['a', 'b'], picks);
    expect(jokers['a'], picks['b']);
    expect(jokers['b'], picks['a']);
  });

  test('Spielerfragen: gemeinsame zuerst, Gegnerfrage zuletzt, '
      'richtige Antwort passt zur Anzeige', () {
    final shared = [for (var i = 0; i < 4; i++) question('s$i')];
    final questions = NetDraw.questionsFor(
      shared: shared,
      joker: question('j'),
      categoryName: 'Geo',
      random: Random(3),
    );
    expect(questions.length, 5);
    expect(questions.last.isJoker, isTrue);
    expect(questions.take(4).every((q) => !q.isJoker), isTrue);
    for (final pq in questions) {
      expect(pq.shownAnswers[pq.correctIndex], pq.question.correctAnswer);
      expect(pq.shownAnswers.toSet(), pq.question.answers.toSet());
    }
  });

  test(
    'Rangfolge: mehr Punkte zuerst, bei Gleichstand die schnellere Zeit',
    () {
      AnsweredQuestion answer({required bool right, required bool joker}) =>
          AnsweredQuestion(
            questionId: 'q',
            categoryName: 'Geo',
            questionText: 'Frage',
            shownAnswers: const ['Richtig', 'Falsch'],
            correctIndex: 0,
            chosenIndex: right ? 0 : 1,
            isJoker: joker,
            timeMs: 1000,
          );
      final scores = [
        Scoring.score([answer(right: true, joker: false)], config), // 1 Punkt
        Scoring.score([answer(right: true, joker: true)], config), // 2 Punkte
        Scoring.score([answer(right: false, joker: false)], config), // 0 Punkte
      ];
      expect(NetDraw.ranking(scores, const [0, 1, 2]), [1, 0, 2]);
    },
  );
}
