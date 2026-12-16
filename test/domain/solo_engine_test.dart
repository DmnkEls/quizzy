import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/domain/pool/play_memory.dart';
import 'package:quizzy/domain/pool/question_pool.dart';
import 'package:quizzy/domain/solo/solo_engine.dart';

import '../helpers/fixtures.dart';

/// Answers the current question correctly or wrongly.
SoloState _answer(SoloEngine e, SoloState s, {required bool correct}) {
  final q = s.current!;
  final wrong = (q.correctIndex + 1) % q.shownAnswers.length;
  return e.answer(
    s,
    chosenIndex: correct ? q.correctIndex : wrong,
    timeMs: 1000,
  );
}

QuestionPool _pool(int perCategory, {int categories = 1}) =>
    QuestionPool.fromSets([
      questionSet('s', [
        for (var c = 0; c < categories; c++)
          category('Kat$c', perCategory, prefix: 'p$c-'),
      ]),
    ]);

void main() {
  group('Modus', () {
    test('parse kennt die Regeln und fällt auf klassisch zurück', () {
      expect(RunRule.parse('blitz'), RunRule.blitz);
      expect(RunRule.parse('survival'), RunRule.survival);
      expect(RunRule.parse('classic'), RunRule.classic);

      expect(RunRule.parse('unbekannt'), RunRule.classic);
    });

    test('Regeln heißen klassisch, blitz und survival', () {
      expect(RunRule.classic.name, 'classic');
      expect(RunRule.blitz.name, 'blitz');
      expect(RunRule.survival.name, 'survival');
    });

    test('eine Wiederholung nutzt dieselben Fragen wie der erste Lauf', () {
      final pool = _pool(12);
      final engine = SoloEngine(random: Random(11), memory: PlayMemory());
      final first = engine.start(mode: RunRule.blitz, pool: pool);
      final second = sameDeckRun(first);
      expect(
        second.deck.map((q) => q.question.id),
        first.deck.map((q) => q.question.id),
      );
      expect(second.answers, isEmpty);
      expect(second.index, 0);
    });
  });

  group('Klassisch solo', () {
    test('spielt zehn Fragen aus der gewählten Kategorie', () {
      final pool = _pool(12, categories: 2);
      final engine = SoloEngine(random: Random(1), memory: PlayMemory());
      final cat = pool.categories.first;
      final s = engine.start(mode: RunRule.classic, pool: pool, category: cat);

      expect(s.deck, hasLength(SoloRules.singleQuestionCount));
      expect(s.deck.every((q) => q.categoryName == cat.name), isTrue);
    });

    test('endet nach der zehnten Frage, nicht früher', () {
      final pool = _pool(12);
      final engine = SoloEngine(random: Random(2), memory: PlayMemory());
      var s = engine.start(
        mode: RunRule.classic,
        pool: pool,
        category: pool.categories.first,
      );
      for (var i = 0; i < 9; i++) {
        s = engine.next(_answer(engine, s, correct: i.isEven));
        expect(s.finished, isFalse, reason: 'Frage ${i + 2}');
      }
      s = engine.next(_answer(engine, s, correct: true));
      expect(s.finished, isTrue);
      expect(SoloScoring.score(s.mode, s.answers).correct, 6);
    });

    test('falsche Antworten beenden den klassischen Lauf nicht', () {
      final pool = _pool(12);
      final engine = SoloEngine(random: Random(3), memory: PlayMemory());
      var s = engine.start(
        mode: RunRule.classic,
        pool: pool,
        category: pool.categories.first,
      );
      s = engine.next(_answer(engine, s, correct: false));
      expect(s.gameOver, isFalse);
      expect(s.finished, isFalse);
    });
  });

  group('Survival', () {
    test('endet beim ersten Fehler, erst nach dem Weiter', () {
      final pool = _pool(12);
      final engine = SoloEngine(random: Random(4), memory: PlayMemory());
      var s = engine.start(mode: RunRule.survival, pool: pool);

      s = engine.next(_answer(engine, s, correct: true));
      s = engine.next(_answer(engine, s, correct: true));
      expect(s.finished, isFalse);

      s = _answer(engine, s, correct: false);
      expect(s.gameOver, isTrue);
      expect(s.finished, isFalse, reason: 'Feedback zuerst zeigen');

      s = engine.next(s);
      expect(s.finished, isTrue);
      final score = SoloScoring.score(s.mode, s.answers);
      expect(score.points, 2);
      expect(score.correct, 2);
      expect(score.wrong, 1);
    });
  });

  group('Blitzrunde', () {
    test('falsche Antwort kostet einen Punkt und endet nicht', () {
      final pool = _pool(12);
      final engine = SoloEngine(random: Random(5), memory: PlayMemory());
      var s = engine.start(mode: RunRule.blitz, pool: pool);

      s = engine.next(_answer(engine, s, correct: true));
      s = engine.next(_answer(engine, s, correct: false));
      s = engine.next(_answer(engine, s, correct: true));
      s = engine.next(_answer(engine, s, correct: true));

      expect(s.finished, isFalse);
      final score = SoloScoring.score(s.mode, s.answers);
      expect(score.correct, 3);
      expect(score.wrong, 1);
      expect(score.points, 3 - 1 * SoloRules.blitzWrongPenalty);
    });

    test('Zeitende beendet die Runde, die offene Frage zählt nicht', () {
      final pool = _pool(12);
      final engine = SoloEngine(random: Random(6), memory: PlayMemory());
      var s = engine.start(mode: RunRule.blitz, pool: pool);
      s = engine.next(_answer(engine, s, correct: true));
      s = engine.endByTime(s);

      expect(s.finished, isTrue);
      expect(s.answers, hasLength(1));
      expect(SoloScoring.score(s.mode, s.answers).points, 1);
    });

    test('endet, sobald der Stapel aufgebraucht ist', () {
      final pool = _pool(5);
      final engine = SoloEngine(random: Random(7), memory: PlayMemory());
      var s = engine.start(mode: RunRule.blitz, pool: pool);
      expect(s.deck, hasLength(5));

      for (var i = 0; i < 5; i++) {
        expect(s.finished, isFalse);
        s = engine.next(_answer(engine, s, correct: true));
      }
      expect(s.finished, isTrue);
    });
  });

  group('Antworten', () {
    test('ein zweiter Tipp auf dieselbe Frage zählt nicht', () {
      final pool = _pool(12);
      final engine = SoloEngine(random: Random(8), memory: PlayMemory());
      var s = engine.start(mode: RunRule.blitz, pool: pool);
      final q = s.current!;
      s = engine.answer(s, chosenIndex: q.correctIndex, timeMs: 500);
      s = engine.answer(s, chosenIndex: (q.correctIndex + 1) % 4, timeMs: 600);
      expect(s.answers, hasLength(1));
      expect(s.answers.single.isCorrect, isTrue);
    });

    test('Weiter ohne Antwort tut nichts', () {
      final pool = _pool(12);
      final engine = SoloEngine(random: Random(9), memory: PlayMemory());
      final s = engine.start(mode: RunRule.survival, pool: pool);
      expect(engine.next(s).index, 0);
    });

    test('Klassisch ohne Kategorie wird abgelehnt', () {
      final engine = SoloEngine(random: Random(10), memory: PlayMemory());
      expect(
        () => engine.start(mode: RunRule.classic, pool: _pool(12)),
        throwsArgumentError,
      );
    });
  });
}
