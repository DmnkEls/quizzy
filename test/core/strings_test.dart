import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/core/strings.dart';

void main() {
  test('Alle Texte sind nicht leer', () {
    expect(S.appName, isNotEmpty);
    expect(S.homePlay, isNotEmpty);
    expect(S.modeLocal, isNotEmpty);
    expect(S.placeholderText, isNotEmpty);
  });
}
