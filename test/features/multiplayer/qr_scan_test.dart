import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/features/multiplayer/qr_scan_screen.dart';

void main() {
  test('Ein Quizzy-Code liefert die Host-Adresse', () {
    expect(hostFromCode('http://192.168.43.1:47480/'), '192.168.43.1');
  });

  test('Fremde Codes und falsche Ports werden abgelehnt', () {
    expect(hostFromCode(null), isNull);
    expect(hostFromCode('https://example.org/'), isNull);
    expect(hostFromCode('http://192.168.43.1:8080/'), isNull);
    expect(hostFromCode('kein link'), isNull);
  });
}
