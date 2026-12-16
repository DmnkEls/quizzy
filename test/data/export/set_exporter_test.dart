import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/export/set_exporter.dart';
import 'package:quizzy/data/import/set_importer.dart';
import 'package:quizzy/data/models/question_set.dart';
import 'package:quizzy/features/sets/prompt_text.dart';

import '../../helpers/fixtures.dart';

void main() {
  test('Export und erneuter Import ergeben dasselbe Set', () {
    final set = questionSet('Export', [
      category('Alpha', 5),
      category('Beta', 6),
    ]).copyWith(description: 'Testset');

    final json = exportSetJson(set);
    final result = const SetImporter().parse(
      json,
      id: 'copy',
      createdAt: DateTime.utc(2026),
    );

    expect(result.errors, isEmpty);
    final back = result.set!;
    expect(back.name, set.name);
    expect(back.description, 'Testset');
    expect(back.categories.map((c) => c.name), ['Alpha', 'Beta']);
    expect(back.questionCount, set.questionCount);
    for (var c = 0; c < set.categories.length; c++) {
      for (var q = 0; q < set.categories[c].questions.length; q++) {
        expect(
          back.categories[c].questions[q].answers,
          set.categories[c].questions[q].answers,
        );
        expect(
          back.categories[c].questions[q].text,
          set.categories[c].questions[q].text,
        );
      }
    }
  });

  test('Prompt enthält die ausgefüllten Werte und keine Platzhalter', () {
    final text = buildSetPrompt(
      topic: '  Filme der 90er ',
      categories: ['Film & Serien', ' Musik ', 'musik', 'Kino-Klassiker'],
      questionsPerCategory: 12,
      difficulty: 'gemischt',
    );
    expect(text, contains('THEMA: Filme der 90er\n'));
    expect(
      text,
      contains('KATEGORIEN: „Film & Serien“, „Musik“, „Kino-Klassiker“'),
    );
    expect(text, contains('FRAGEN PRO KATEGORIE: 12'));
    expect(text, contains('SCHWIERIGKEIT: gemischt'));
    expect(text, isNot(contains('{{')));
  });

  test('Ohne gewählte Kategorien überlässt der Prompt die Auswahl der KI', () {
    final text = buildSetPrompt(
      topic: 'Tiere',
      categories: const [],
      questionsPerCategory: 10,
      difficulty: 'leicht',
    );
    expect(text, contains('KATEGORIEN: frei wählen'));
  });

  test('Der exportierte Name ist im Format quizzy-set', () {
    final json = exportSetJson(
      QuestionSet(
        id: 'x',
        name: 'X',
        createdAt: DateTime.utc(2026),
        categories: const [],
      ),
    );
    expect(json, contains('"format": "quizzy-set"'));
  });
}
