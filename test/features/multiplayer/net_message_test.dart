import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/features/multiplayer/transport/net_message.dart';

void main() {
  test('Nachricht überlebt Kodierung und Dekodierung', () {
    const message = NetMessage(NetType.answer, {'qi': 2, 'chosen': null});
    final line = message.encodeLine();
    expect(line.endsWith('\n'), isTrue);
    final decoded = NetMessage.decodeLine(line.trim());
    expect(decoded?.type, NetType.answer);
    expect(decoded?.data, {'qi': 2, 'chosen': null});
  });

  test('kaputte Zeilen werden verworfen statt das Spiel zu stören', () {
    expect(NetMessage.decodeLine(''), isNull);
    expect(NetMessage.decodeLine('kein json'), isNull);
    expect(NetMessage.decodeLine('[1, 2]'), isNull);
    expect(NetMessage.decodeLine('{"d": {}}'), isNull);
    expect(NetMessage.decodeLine('{"t": "x", "d": 5}'), isNull);
  });

  test('fehlende Daten sind eine leere Map', () {
    final decoded = NetMessage.decodeLine('{"t": "lobby"}');
    expect(decoded?.type, 'lobby');
    expect(decoded?.data, isEmpty);
  });
}
