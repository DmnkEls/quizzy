import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/import/set_importer.dart';
import 'package:quizzy/data/import/set_validator.dart';

void main() {
  test('HTML-Entities außerhalb von Unicode führen nicht zum Absturz', () {
    const raw = '{"format":"quizzy-set","version":1,"name":"&#99999999;"}';
    late ValidationResult result;
    expect(() {
      result = const SetImporter().parse(
        raw,
        id: 'x',
        createdAt: DateTime(2026),
      );
    }, returnsNormally);
    expect(result.isValid, isFalse);
  });

  test('Zu große Hex-Entities bleiben unverändert', () {
    expect(
      SetImporter.repairPastedJson('"a &#x110000; b &#xFFFFFFFFFFFFFFFFFFFF;"'),
      '"a &#x110000; b &#xFFFFFFFFFFFFFFFFFFFF;"',
    );
  });

  test('Gültige Entities werden weiter dekodiert', () {
    expect(
      SetImporter.repairPastedJson('"&#65;&#x42;&amp;&lt;&quot;"'),
      r'"AB&<\""',
    );
  });
}
