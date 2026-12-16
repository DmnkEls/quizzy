import 'package:material_ui/material_ui.dart' show MaterialApp;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:quizzy/core/navigation.dart';
import 'package:quizzy/data/models/answered_question.dart';
import 'package:quizzy/data/models/category.dart';
import 'package:quizzy/data/models/match_record.dart';
import 'package:quizzy/data/models/player.dart';
import 'package:quizzy/data/models/question.dart';
import 'package:quizzy/data/models/question_set.dart';
import 'package:quizzy/data/repositories/play_memory_repository.dart';
import 'package:quizzy/domain/pool/play_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

AnsweredQuestion _answer({int? chosen = 1, int bet = 0, bool joker = false}) =>
    AnsweredQuestion(
      questionId: 'q1',
      categoryName: 'Geo',
      questionText: 'Wie heißt die Hauptstadt?',
      shownAnswers: const ['Berlin', 'Wien', 'Bern', 'Rom'],
      correctIndex: 0,
      chosenIndex: chosen,
      isJoker: joker,
      timeMs: 1200,
      bet: bet,
    );

MatchRecord _record({String id = 'm1', String? winner = 'Lena'}) => MatchRecord(
  id: id,
  playedAt: DateTime.utc(2026, 12, 16, 10),
  mode: MatchRecord.modeLocal,
  rule: 'blitz',
  categoryName: 'Geo',
  winnerName: winner,
  results: const [
    PlayerResult(
      name: 'Lena',
      correct: 3,
      wrong: 1,
      points: 4,
      totalTimeMs: 900,
    ),
  ],
);

void main() {
  test('Player: Gleichheit, Kopie und JSON', () {
    const a = Player(id: '1', name: 'Lena');
    expect(a, const Player(id: '1', name: 'Lena'));
    expect(a.hashCode, const Player(id: '1', name: 'Lena').hashCode);
    expect(a == const Player(id: '2', name: 'Lena'), isFalse);
    expect(a.copyWith(name: 'Tom'), const Player(id: '1', name: 'Tom'));
    expect(a.copyWith(id: '9').id, '9');
    expect(Player.fromJson(a.toJson()), a);
  });

  test('Category: Gleichheit, Kopie und Hash', () {
    final q = [
      const Question(id: 'q', text: 'T', answers: ['a', 'b']),
    ];
    final a = Category(id: 'geo', name: 'Geo', icon: 'map', questions: q);
    final same = a.copyWith();
    expect(a, same);
    expect(a.hashCode, same.hashCode);
    expect(a == same.copyWith(icon: 'x'), isFalse);
    expect(a == same.copyWith(name: 'Other'), isFalse);
    expect(a.copyWith(questions: const []).questions, isEmpty);
    expect(a.copyWith(id: 'x').id, 'x');
  });

  test('AnsweredQuestion: Gleichheit unterscheidet alle Felder', () {
    final a = _answer();
    expect(a, _answer());
    expect(a.hashCode, _answer().hashCode);
    expect(a == _answer(chosen: 2), isFalse);
    expect(a == _answer(bet: 3), isFalse);
    expect(a == _answer(joker: true), isFalse);
    expect(a.hashCode, isNot(_answer(bet: 3).hashCode));
    expect(AnsweredQuestion.fromJson(a.toJson()), a);
  });

  test('MatchRecord: Gleichheit, Hash und JSON', () {
    final a = _record();
    expect(a, _record());
    expect(a.hashCode, _record().hashCode);
    expect(a == _record(id: 'm2'), isFalse);
    expect(a == _record(winner: null), isFalse);
    expect(MatchRecord.fromJson(a.toJson()), a);
  });

  test('QuestionSet: Gleichheit, Hash und Kopie', () {
    final createdAt = DateTime.utc(2026, 1, 2);
    final a = QuestionSet(
      id: 's',
      name: 'Set',
      createdAt: createdAt,
      categories: const [],
      description: 'Beschreibung',
      isDefault: true,
      enabled: false,
    );
    final same = QuestionSet(
      id: 's',
      name: 'Set',
      createdAt: createdAt,
      categories: const [],
      description: 'Beschreibung',
      isDefault: true,
      enabled: false,
    );
    expect(a, same);
    expect(a.hashCode, same.hashCode);
    expect(a.copyWith(enabled: true) == a, isFalse);
    expect(a.copyWith(name: 'Neu').name, 'Neu');
    expect(a.copyWith(enabled: true).enabled, isTrue);
    expect(a.copyWith(isDefault: false).isDefault, isFalse);
  });

  test('PlayMemoryRepository: leer, kaputt, speichern und laden', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = PlayMemoryRepository(prefs);
    expect(repo.load().toJson(), PlayMemory().toJson());

    await prefs.setString('play_memory', 'kein json {');
    expect(repo.load().toJson(), PlayMemory().toJson());

    await prefs.setString('play_memory', '[1,2]');
    expect(repo.load().toJson(), PlayMemory().toJson());

    final memory = PlayMemory(match: 4);
    await repo.save(memory);
    expect(repo.load().toJson(), memory.toJson());
  });

  testWidgets('backToSets: ohne Stapel geht es zur Setsübersicht', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/x',
      routes: [
        GoRoute(path: '/sets', builder: (_, _) => const Text('SETS')),
        GoRoute(
          path: '/x',
          builder: (context, _) => Builder(
            builder: (context) => GestureDetector(
              onTap: () => backToSets(context),
              child: const Text('X'),
            ),
          ),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.tap(find.text('X'));
    await tester.pumpAndSettle();
    expect(find.text('SETS'), findsOneWidget);
  });
}
