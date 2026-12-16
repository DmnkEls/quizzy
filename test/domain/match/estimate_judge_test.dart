import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/models/answered_question.dart';
import 'package:quizzy/domain/match/estimate_judge.dart';
import 'package:quizzy/domain/match/match_config.dart';
import 'package:quizzy/domain/match/scoring.dart';

AnsweredQuestion _answer(double? guess, {int timeMs = 1000, bool? won}) =>
    AnsweredQuestion(
      questionId: 'q',
      categoryName: 'C',
      questionText: 'Wie hoch?',
      shownAnswers: const ['3,7'],
      correctIndex: 0,
      chosenIndex: null,
      isJoker: false,
      timeMs: timeMs,
      unit: 'Mio.',
      guess: guess,
      estimateWon: won,
    );

void main() {
  group('EstimateJudge', () {
    test('the closest guess wins', () {
      final won = EstimateJudge.winners(
        correct: 3.7,
        guesses: [4.2, 3.5, 9],
        timesMs: [1000, 1000, 1000],
      );
      expect(won, [false, true, false]);
    });

    test('equal distance: the faster player wins', () {
      final won = EstimateJudge.winners(
        correct: 10,
        guesses: [12, 8],
        timesMs: [5000, 2000],
      );
      expect(won, [false, true]);
    });

    test('no guess never wins, and nobody wins without guesses', () {
      expect(
        EstimateJudge.winners(
          correct: 5,
          guesses: [null, 7],
          timesMs: [100, 9000],
        ),
        [false, true],
      );
      expect(
        EstimateJudge.winners(
          correct: 5,
          guesses: [null, null],
          timesMs: [1, 2],
        ),
        [false, false],
      );
    });

    test('a correct guess is the closest possible', () {
      expect(
        EstimateJudge.winners(
          correct: 3.7,
          guesses: [3.7, 3.6],
          timesMs: [3000, 1000],
        ),
        [true, false],
      );
    });
  });

  group('Scoring with estimates', () {
    test('a won estimate scores like a correct answer', () {
      final score = Scoring.score([
        _answer(3.5, won: true),
        _answer(9, won: false),
      ], const MatchConfig());
      expect(score.points, 1);
      expect(score.correct, 1);
      expect(score.wrong, 1);
    });

    test('an unresolved estimate does not score', () {
      final score = Scoring.score([_answer(3.5)], const MatchConfig());
      expect(score.points, 0);
    });

    test('estimates round-trip through JSON with guess and result', () {
      final json = _answer(3.5, won: true).toJson();
      final back = AnsweredQuestion.fromJson(json);
      expect(back.guess, 3.5);
      expect(back.estimateWon, isTrue);
      expect(back.isEstimate, isTrue);
      expect(back.isCorrect, isTrue);
    });
  });

  group('Solo tolerance', () {
    test('within 10 percent counts as right', () {
      expect(EstimateJudge.withinTolerance(3.4, 3.7), isTrue);
      expect(EstimateJudge.withinTolerance(4.0, 3.7), isTrue);
      expect(EstimateJudge.withinTolerance(4.1, 3.7), isFalse);
    });

    test('for zero only the exact value counts', () {
      expect(EstimateJudge.withinTolerance(0, 0), isTrue);
      expect(EstimateJudge.withinTolerance(0.1, 0), isFalse);
    });
  });
}
