import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/import/set_importer.dart';

void main() {
  test('bundled default set passes the validator without warnings', () {
    final raw = File('assets/sets/default_de.json').readAsStringSync();
    final result = const SetImporter().parse(raw, id: 'default');
    expect(result.errors, isEmpty);
    expect(result.warnings, isEmpty);
    final set = result.set!;
    expect(set.categories, hasLength(20));
    for (final category in set.categories) {
      expect(category.questions.length, greaterThanOrEqualTo(15));
    }
    expect(set.questionCount, 2682);
    final fingerprints = {
      for (final c in set.categories)
        for (final q in c.questions) q.fingerprint,
    };
    expect(fingerprints, hasLength(2682));
  });
}
