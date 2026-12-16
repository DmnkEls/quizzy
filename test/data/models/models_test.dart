import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/models/answered_question.dart';
import 'package:quizzy/data/models/category.dart';
import 'package:quizzy/data/models/match_record.dart';
import 'package:quizzy/data/models/player.dart';
import 'package:quizzy/data/models/question.dart';
import 'package:quizzy/data/models/question_set.dart';

const _question = Question(
  id: 'q1',
  text: 'Wie heißt die Hauptstadt von Kanada?',
  answers: ['Ottawa', 'Toronto', 'Montreal', 'Vancouver'],
  explanation: 'Ottawa liegt in Ontario.',
  difficulty: 2,
);

void main() {
  test('Question roundtrip', () {
    expect(Question.fromJson(_question.toJson()), _question);
    expect(_question.correctAnswer, 'Ottawa');
  });

  test('Questions differing only in case share a fingerprint', () {
    final other = _question.copyWith(
      id: 'q2',
      text: 'wie heißt die HAUPTSTADT von kanada',
      answers: ['ottawa', 'a', 'b', 'c'],
    );
    expect(other.fingerprint, _question.fingerprint);
  });

  test('QuestionSet roundtrip', () {
    final set = QuestionSet(
      id: 's1',
      name: 'Test',
      description: 'Beschreibung',
      createdAt: DateTime.utc(2026, 12, 14, 10),
      categories: const [
        Category(
          id: 'geo',
          name: 'Geo',
          icon: 'public',
          questions: [_question],
        ),
      ],
    );
    expect(QuestionSet.fromJson(set.toJson()), set);
    expect(set.questionCount, 1);
  });

  test('Player, MatchRecord and AnsweredQuestion roundtrip', () {
    const player = Player(id: 'p1', name: 'Lena');
    expect(Player.fromJson(player.toJson()), player);

    final record = MatchRecord(
      id: 'm1',
      playedAt: DateTime.utc(2026, 12, 14),
      mode: MatchRecord.modeLocal,
      categoryName: 'Geografie',
      winnerName: 'Lena',
      results: const [
        PlayerResult(
          name: 'Lena',
          correct: 4,
          wrong: 1,
          points: 5,
          totalTimeMs: 40000,
        ),
      ],
    );
    expect(MatchRecord.fromJson(record.toJson()), record);

    const answered = AnsweredQuestion(
      questionId: 'q1',
      categoryName: 'Geo',
      questionText: 'Frage',
      shownAnswers: ['b', 'a', 'c', 'd'],
      correctIndex: 1,
      chosenIndex: null,
      isJoker: true,
      timeMs: 20000,
    );
    expect(AnsweredQuestion.fromJson(answered.toJson()), answered);
    expect(answered.isCorrect, isFalse);
  });
}
