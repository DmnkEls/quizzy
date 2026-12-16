import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/core/utils/text_normalize.dart';

void main() {
  test('normalizeText folds umlauts, punctuation and spaces', () {
    expect(normalizeText('Ä-Bär?!  '), 'ae baer');
    expect(normalizeText('  Straße,  Köln '), 'strasse koeln');
  });

  test('fingerprint ignores case and punctuation', () {
    expect(
      questionFingerprint('Wie heißt die Hauptstadt?', 'Berlin'),
      questionFingerprint('wie HEISST die hauptstadt', 'berlin!'),
    );
    expect(
      questionFingerprint('Frage A', 'Berlin'),
      isNot(questionFingerprint('Frage A', 'Bonn')),
    );
  });

  test('slugify builds ids', () {
    expect(slugify('Film & Serien'), 'film-serien');
    expect(slugify('???'), 'kategorie');
  });
}
