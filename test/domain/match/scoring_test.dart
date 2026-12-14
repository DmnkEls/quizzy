import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/models/answered_question.dart';
import 'package:quizzy/domain/match/match_config.dart';
import 'package:quizzy/domain/match/scoring.dart';

AnsweredQuestion _a({
  required bool correct,
  bool joker = false,
  int time = 1000,
  bool timeout = false,
}) => AnsweredQuestion(
  questionId: 'q',
  categoryName: 'Geo',
  questionText: 'Frage',
  shownAnswers: const ['a', 'b', 'c', 'd'],
  correctIndex: 0,
  chosenIndex: timeout ? null : (correct ? 0 : 1),
  isJoker: joker,
  timeMs: time,
);

const _config = MatchConfig();

void main() {
  test('correct Gegnerfrage counts 2 points', () {
    final s = Scoring.score([
      _a(correct: true),
      _a(correct: true, joker: true),
    ], _config);
    expect(s.points, 3);
    expect(s.correct, 2);
    expect(s.jokerCorrect, isTrue);
  });

  test('timeout counts as wrong', () {
    final s = Scoring.score([_a(correct: false, timeout: true)], _config);
    expect(s.points, 0);
    expect(s.wrong, 1);
  });

  test('more points wins', () {
    final a = Scoring.score([_a(correct: true)], _config);
    final b = Scoring.score([_a(correct: false)], _config);
    expect(Scoring.winnerOf([a, b]), 0);
    expect(Scoring.winnerOf([b, a]), 1);
  });

  test('equal points: faster player wins', () {
    final a = Scoring.score([_a(correct: true, time: 3000)], _config);
    final b = Scoring.score([_a(correct: true, time: 2000)], _config);
    expect(Scoring.winnerOf([a, b]), 1);
  });

  test('exactly equal is a draw', () {
    final a = Scoring.score([_a(correct: true, time: 2000)], _config);
    final b = Scoring.score([_a(correct: true, time: 2000)], _config);
    expect(Scoring.winnerOf([a, b]), isNull);
  });
}
