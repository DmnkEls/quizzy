import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/export/set_exporter.dart';
import 'package:quizzy/data/import/set_validator.dart';
import 'package:quizzy/data/models/question.dart';
import 'package:quizzy/data/models/question_set.dart';
import 'package:quizzy/data/models/category.dart';

Map<String, dynamic> _quiz(String n) => {
  'question': 'Quiz $n?',
  'correct': 'Antwort $n',
  'wrong': ['a $n', 'b $n', 'c $n'],
  'difficulty': 2,
};

Map<String, dynamic> _estimate(String n, Object answer, {String? unit}) => {
  'type': 'estimate',
  'question': 'Schätzung $n?',
  'answer': answer,
  'unit': ?unit,
  'difficulty': 2,
};

Map<String, dynamic> _set(int version, List<Map<String, dynamic>> questions) =>
    {
      'format': 'quizzy-set',
      'version': version,
      'name': 'Test',
      'categories': [
        {'name': 'Mix', 'questions': questions},
      ],
    };

List<Map<String, dynamic>> _padQuiz(int n) => [
  for (var i = 0; i < n; i++) _quiz('$i'),
];

void main() {
  const validator = SetValidator();
  ValidationResult run(Object json) =>
      validator.validate(json, id: 'x', createdAt: DateTime(2026));

  test('version 2 accepts estimates with a comma and a dot', () {
    final questions = [
      ..._padQuiz(3),
      _estimate('a', 3.7, unit: 'Mio. Einwohner'),
      _estimate('b', '12.5', unit: 'km'),
    ];
    final result = run(_set(2, questions));
    expect(result.isValid, isTrue, reason: '${result.errors}');
    final estimates = result.set!.categories.single.questions
        .where((q) => q.isEstimate)
        .toList();
    expect(estimates.map((q) => q.correctAnswer), ['3,7', '12,5']);
    expect(estimates.first.unit, 'Mio. Einwohner');
  });

  test('version 1 rejects estimates with a clear warning', () {
    final result = run(
      _set(1, [..._padQuiz(5), _estimate('a', 3, unit: 'km')]),
    );
    expect(result.isValid, isTrue);
    expect(
      result.set!.categories.single.questions.where((q) => q.isEstimate),
      isEmpty,
    );
    expect(result.warnings.any((w) => w.contains('version": 2')), isTrue);
  });

  test('an estimate without unit or number is dropped', () {
    final result = run(
      _set(2, [
        ..._padQuiz(5),
        _estimate('a', 3),
        _estimate('b', 'viel', unit: 'km'),
      ]),
    );
    final questions = result.set!.categories.single.questions;
    expect(questions.where((q) => q.isEstimate), isEmpty);
    expect(result.warnings.length, greaterThanOrEqualTo(2));
  });

  test('round trip keeps estimates and writes version 2', () {
    const question = Question(
      id: 'e',
      text: 'Wie hoch?',
      answers: ['3,7'],
      unit: 'm',
    );
    final set = QuestionSet(
      id: 's',
      name: 'Round',
      createdAt: DateTime(2026),
      categories: [
        Category(
          id: 'c',
          name: 'C',
          icon: '',
          questions: [
            question,
            for (var i = 0; i < 5; i++)
              Question(
                id: 'q$i',
                text: 'Quiz $i?',
                answers: ['Richtig $i', 'f1 $i', 'f2 $i', 'f3 $i'],
              ),
          ],
        ),
      ],
    );
    final text = exportSetJson(set);
    expect(text, contains('"version": 2'));
    final back = run(const JsonDecoder().convert(text) as Object);
    expect(back.isValid, isTrue, reason: '${back.errors} ${back.warnings}');
    expect(
      back.set!.categories.single.questions.where((q) => q.isEstimate).length,
      1,
    );
  });
}
