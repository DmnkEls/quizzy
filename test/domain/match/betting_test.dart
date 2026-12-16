import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/models/answered_question.dart';
import 'package:quizzy/data/models/player.dart';
import 'package:quizzy/domain/match/match_config.dart';
import 'package:quizzy/domain/match/match_engine.dart';
import 'package:quizzy/domain/match/match_state.dart';
import 'package:quizzy/domain/match/scoring.dart';
import 'package:quizzy/domain/pool/question_pool.dart';

import '../../helpers/fixtures.dart';

const _players = [
  Player(id: 'a', name: 'Dominik'),
  Player(id: 'b', name: 'Lena'),
];

QuestionPool _pool() => QuestionPool.fromSets([
  questionSet('s', [
    for (final n in ['Geo', 'Sport', 'Film', 'Musik', 'Essen', 'Technik'])
      category(n, 15),
  ]),
]);

/// Starts a betting match and moves on to the answering phase.
MatchState _answeringState(MatchEngine engine) {
  var s = engine.start(players: _players, pool: _pool());
  s = engine.chooseCategory(s, s.categoryOptions.first.id);
  s = engine.chooseJoker(s, s.jokerOptions[s.currentPlayer]!.first.id);
  s = engine.confirmHandover(s);
  s = engine.chooseJoker(s, s.jokerOptions[s.currentPlayer]!.first.id);
  expect(s.phase, MatchPhase.answering);
  return s;
}

AnsweredQuestion _answered({
  required bool correct,
  required int bet,
  bool joker = false,
}) => AnsweredQuestion(
  questionId: 'q',
  categoryName: 'Geo',
  questionText: 'Frage',
  shownAnswers: const ['A', 'B', 'C', 'D'],
  correctIndex: 0,
  chosenIndex: correct ? 0 : 1,
  isJoker: joker,
  timeMs: 1000,
  bet: bet,
);

void main() {
  const betting = MatchConfig(betting: true);

  test('betting is off by default', () {
    expect(const MatchConfig().betting, isFalse);
    expect(const MatchConfig().copyWith(betting: true).betting, isTrue);
  });

  test('the question waits for the bet', () {
    final engine = MatchEngine(config: betting, random: Random(1));
    final s = _answeringState(engine);
    expect(s.currentBet, isNull);

    // Answering before a bet is ignored.
    final early = engine.answer(s, chosenIndex: 0, timeMs: 500);
    expect(early.currentAnswer, isNull);

    final bet = engine.placeBet(s, 3);
    expect(bet.currentBet, 3);
    // A second bet for the same question is ignored.
    expect(engine.placeBet(bet, 1).currentBet, 3);

    final answered = engine.answer(bet, chosenIndex: 0, timeMs: 500);
    expect(answered.currentAnswer!.bet, 3);
  });

  test('bets outside 1 to 3 are rejected', () {
    final engine = MatchEngine(config: betting, random: Random(1));
    final s = _answeringState(engine);
    expect(engine.placeBet(s, 0).currentBet, isNull);
    expect(engine.placeBet(s, 4).currentBet, isNull);
  });

  test('each question needs its own bet', () {
    final engine = MatchEngine(config: betting, random: Random(1));
    var s = engine.placeBet(_answeringState(engine), 2);
    s = engine.answer(s, chosenIndex: 0, timeMs: 500);
    s = engine.next(s);
    expect(s.questionIndex, 1);
    expect(s.currentBet, isNull);
    s = engine.placeBet(s, 1);
    expect(s.currentBet, 1);
  });

  test('a correct answer wins the bet, a wrong one loses it', () {
    const config = MatchConfig(betting: true);
    final score = Scoring.score([
      _answered(correct: true, bet: 3),
      _answered(correct: false, bet: 2),
    ], config);
    expect(score.points, 1);
    expect(score.correct, 1);
    expect(score.wrong, 1);
  });

  test('the Gegnerfrage counts double the bet', () {
    const config = MatchConfig(betting: true);
    final score = Scoring.score([
      _answered(correct: true, bet: 2, joker: true),
      _answered(correct: false, bet: 3, joker: true),
    ], config);
    expect(score.points, 4 - 3);
    expect(score.jokerCorrect, isFalse);
  });

  test('a timeout loses the bet', () {
    const config = MatchConfig(betting: true);
    const timeout = AnsweredQuestion(
      questionId: 'q',
      categoryName: 'Geo',
      questionText: 'Frage',
      shownAnswers: ['A', 'B', 'C', 'D'],
      correctIndex: 0,
      chosenIndex: null,
      isJoker: false,
      timeMs: 20000,
      bet: 3,
    );
    expect(Scoring.score([timeout], config).points, -3);
  });

  test('without betting the scoring stays as before', () {
    final score = Scoring.score([
      _answered(correct: true, bet: 0),
      _answered(correct: false, bet: 0),
    ], const MatchConfig());
    expect(score.points, 1);
  });

  test('bet survives a JSON round trip', () {
    final a = _answered(correct: true, bet: 2);
    expect(AnsweredQuestion.fromJson(a.toJson()), a);
  });
}
