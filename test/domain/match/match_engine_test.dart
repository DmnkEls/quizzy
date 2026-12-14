import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/models/player.dart';
import 'package:quizzy/domain/match/match_config.dart';
import 'package:quizzy/domain/match/match_engine.dart';
import 'package:quizzy/domain/match/match_state.dart';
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

void main() {
  late MatchEngine engine;

  setUp(() => engine = MatchEngine(random: Random(42)));

  test('MatchConfig defaults follow the plan', () {
    const c = MatchConfig();
    expect(c.questionsPerPlayer, 5);
    expect(c.categoryOptions, 4);
    expect(c.jokerOptions, 4);
    expect(c.pointsPerJoker, 2);
    expect(c.timeLimitSeconds, 20);
    expect(c.copyWith(timeLimitSeconds: () => null).timeLimitSeconds, isNull);
  });

  test('offers 4 different categories', () {
    final s = engine.start(players: _players, pool: _pool());
    expect(s.categoryOptions, hasLength(4));
    expect(s.categoryOptions.map((c) => c.id).toSet(), hasLength(4));
    expect(s.phase, MatchPhase.categoryPick);
    expect(s.currentPlayer, 0);
  });

  test('joker options do not overlap the shared questions or each other', () {
    var s = engine.start(players: _players, pool: _pool());
    s = engine.chooseCategory(s, s.categoryOptions.first.id);
    final shared = s.sharedQuestions.map((q) => q.id).toSet();
    final a = s.jokerOptions[0]!.map((q) => q.id).toSet();
    final b = s.jokerOptions[1]!.map((q) => q.id).toSet();
    expect(shared, hasLength(4));
    expect(a, hasLength(4));
    expect(b, hasLength(4));
    expect(a.intersection(shared), isEmpty);
    expect(b.intersection(shared), isEmpty);
    expect(a.intersection(b), isEmpty);
  });

  test('full match follows the phase order and builds 5 questions each', () {
    final phases = <MatchPhase>[];
    var s = engine.start(players: _players, pool: _pool());
    phases.add(s.phase);
    s = engine.chooseCategory(s, s.categoryOptions.first.id);
    phases.add(s.phase);
    final jokerForLena = s.jokerOptions[0]!.first;
    s = engine.chooseJoker(s, jokerForLena.id);
    phases.add(s.phase);
    expect(s.currentPlayer, 1);
    s = engine.confirmHandover(s);
    phases.add(s.phase);
    final jokerForDominik = s.jokerOptions[1]!.last;
    s = engine.chooseJoker(s, jokerForDominik.id);
    phases.add(s.phase);

    for (var p = 0; p < 2; p++) {
      final qs = s.questions[p]!;
      expect(qs, hasLength(5));
      expect(qs.last.isJoker, isTrue);
      expect(qs.take(4).every((q) => !q.isJoker), isTrue);
      for (final q in qs) {
        expect(q.shownAnswers[q.correctIndex], q.question.correctAnswer);
      }
    }
    expect(s.questions[1]!.last.question.id, jokerForLena.id);
    expect(s.questions[0]!.last.question.id, jokerForDominik.id);
    expect(
      s.questions[0]!.take(4).map((q) => q.question.id),
      s.questions[1]!.take(4).map((q) => q.question.id),
    );

    // Lena holds the phone and answers first.
    expect(s.currentPlayer, 1);
    for (var i = 0; i < 5; i++) {
      s = engine.answer(s, chosenIndex: 0, timeMs: 1000);
      s = engine.next(s);
    }
    phases.add(s.phase);
    expect(s.currentPlayer, 0);
    s = engine.confirmHandover(s);
    phases.add(s.phase);
    for (var i = 0; i < 5; i++) {
      s = engine.answer(s, chosenIndex: null, timeMs: 20000);
      s = engine.next(s);
    }
    phases.add(s.phase);

    expect(phases, [
      MatchPhase.categoryPick,
      MatchPhase.jokerPick,
      MatchPhase.handover,
      MatchPhase.jokerPick,
      MatchPhase.answering,
      MatchPhase.handover,
      MatchPhase.answering,
      MatchPhase.result,
    ]);
    expect(s.answersOf(0), hasLength(5));
    expect(s.answersOf(1), hasLength(5));
  });

  test('a second answer to the same question is ignored', () {
    var s = engine.start(players: _players, pool: _pool());
    s = engine.chooseCategory(s, s.categoryOptions.first.id);
    s = engine.chooseJoker(s, s.jokerOptions[0]!.first.id);
    s = engine.confirmHandover(s);
    s = engine.chooseJoker(s, s.jokerOptions[1]!.first.id);
    s = engine.answer(s, chosenIndex: 1, timeMs: 500);
    s = engine.answer(s, chosenIndex: 2, timeMs: 900);
    expect(s.answersOf(1), hasLength(1));
    expect(s.answersOf(1).single.chosenIndex, 1);
  });

  test('small categories still work with shared joker options', () {
    final pool = QuestionPool.fromSets([
      questionSet('s', [category('Mini', 5)]),
    ]);
    var s = engine.start(players: _players, pool: pool);
    expect(s.categoryOptions, hasLength(1));
    s = engine.chooseCategory(s, 'mini');
    expect(s.jokerOptions[0], hasLength(1));
    expect(s.jokerOptions[1], hasLength(1));
  });

  test('wrong phase throws', () {
    final s = engine.start(players: _players, pool: _pool());
    expect(() => engine.next(s), throwsStateError);
  });
}
