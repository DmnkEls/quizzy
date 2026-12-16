import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/features/sets/prompt_text.dart';

void main() {
  test('Schwierigkeit beschreibt die Verteilung der difficulty-Werte', () {
    String prompt(String difficulty) => buildSetPrompt(
      topic: 'Test',
      categories: const [],
      questionsPerCategory: 5,
      difficulty: difficulty,
    );

    expect(
      prompt('leicht'),
      contains('SCHWIERIGKEIT: leicht (alle Fragen difficulty 1)'),
    );
    expect(
      prompt('schwer'),
      contains('SCHWIERIGKEIT: schwer (alle Fragen difficulty 3)'),
    );
    expect(
      prompt('gemischt'),
      contains('SCHWIERIGKEIT: gemischt (etwa ein Drittel'),
    );
  });

  test('Regeln verlangen eindeutige, nicht verratende Antworten', () {
    final text = buildSetPrompt(
      topic: 'Test',
      categories: const [],
      questionsPerCategory: 5,
      difficulty: 'gemischt',
    );
    expect(text, contains('verrät die Frage nicht'));
    expect(text, contains('Im Zweifel eine andere Frage wählen'));
    expect(text, isNot(contains('{{')));
  });
}
