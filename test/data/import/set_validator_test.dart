import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/core/strings.dart';
import 'package:quizzy/data/import/set_importer.dart';

Map<String, dynamic> _q(String text, {String? correct, List<Object?>? wrong}) =>
    {
      'question': text,
      'correct': correct ?? 'Richtig $text',
      'wrong': wrong ?? ['A $text', 'B $text', 'C $text'],
      'difficulty': 2,
    };

Map<String, dynamic> _set({
  List<Map<String, dynamic>>? questions,
  String icon = 'public',
}) => {
  'format': 'quizzy-set',
  'version': 1,
  'name': 'Testset',
  'categories': [
    {
      'name': 'Geografie',
      'icon': icon,
      'questions': questions ?? [for (var i = 1; i <= 5; i++) _q('Frage $i')],
    },
  ],
};

const _importer = SetImporter();

void main() {
  test('valid set imports without errors', () {
    final result = _importer.parse(jsonEncode(_set()));
    expect(result.errors, isEmpty);
    expect(result.warnings, isEmpty);
    expect(result.set!.categories.single.questions, hasLength(5));
    expect(
      result.set!.categories.single.questions.first.answers.first,
      'Richtig Frage 1',
    );
  });

  test('invalid JSON is rejected', () {
    final result = _importer.parse('{ kaputt');
    expect(result.errors, [S.importErrorJson]);
  });

  test('wrong format is rejected', () {
    final json = _set()..['format'] = 'other';
    expect(_importer.parse(jsonEncode(json)).errors, [S.importErrorFormat]);
  });

  test('missing name is rejected', () {
    final json = _set()..remove('name');
    expect(
      _importer.parse(jsonEncode(json)).errors,
      contains(S.importErrorName),
    );
  });

  test('question with missing field is skipped', () {
    final questions = [
      for (var i = 1; i <= 5; i++) _q('Frage $i'),
      {'question': 'Ohne Antworten'},
    ];
    final result = _importer.parse(jsonEncode(_set(questions: questions)));
    expect(result.isValid, isTrue);
    expect(result.set!.categories.single.questions, hasLength(5));
    expect(result.warnings.single, contains('Ohne Antworten'));
  });

  test('only two wrong answers skips the question', () {
    final questions = [
      for (var i = 1; i <= 5; i++) _q('Frage $i'),
      _q('Zwei falsche', wrong: ['x', 'y']),
    ];
    final result = _importer.parse(jsonEncode(_set(questions: questions)));
    expect(result.set!.categories.single.questions, hasLength(5));
    expect(result.warnings.single, S.importQuestionAnswers('Zwei falsche'));
  });

  test('duplicate answers skip the question', () {
    final questions = [
      for (var i = 1; i <= 5; i++) _q('Frage $i'),
      _q('Doppelt', correct: 'Berlin', wrong: ['berlin', 'Bonn', 'Köln']),
    ];
    final result = _importer.parse(jsonEncode(_set(questions: questions)));
    expect(result.set!.categories.single.questions, hasLength(5));
    expect(result.warnings.single, S.importQuestionAnswers('Doppelt'));
  });

  test('category with 4 questions is not playable', () {
    final questions = [for (var i = 1; i <= 4; i++) _q('Frage $i')];
    final result = _importer.parse(jsonEncode(_set(questions: questions)));
    expect(result.errors, [S.importErrorNoPlayableCategory]);
    expect(result.warnings, [S.importCategoryTooSmall('Geografie', 4)]);
  });

  test('unknown icon falls back with a warning', () {
    final result = _importer.parse(jsonEncode(_set(icon: 'rocket')));
    expect(result.set!.categories.single.icon, 'quiz');
    expect(result.warnings, [S.importUnknownIcon('Geografie', 'rocket')]);
  });

  test('JSON inside a code block is found', () {
    final raw = '```json\n${jsonEncode(_set())}\n```';
    expect(_importer.parse(raw).isValid, isTrue);
  });

  test('text before and after the JSON is ignored', () {
    final raw = 'Hier ist dein Set:\n${jsonEncode(_set())}\nViel Spaß!';
    expect(_importer.parse(raw).isValid, isTrue);
  });

  test('duplicates inside the set are removed', () {
    final questions = [
      for (var i = 1; i <= 5; i++) _q('Frage $i'),
      _q('frage 1!', correct: 'richtig frage 1'),
    ];
    final result = _importer.parse(jsonEncode(_set(questions: questions)));
    expect(result.set!.categories.single.questions, hasLength(5));
    expect(result.warnings, [S.importDuplicatesRemoved(1)]);
  });
}
