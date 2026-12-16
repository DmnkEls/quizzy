import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/features/multiplayer/transport/discovery.dart';
import 'package:quizzy/features/multiplayer/transport/lan_transport.dart';
import 'package:quizzy/features/multiplayer/transport/net_message.dart';
import 'package:quizzy/features/multiplayer/transport/web_host.dart';

Future<T> nextOf<T>(Stream<LanEvent> events) async {
  return (await events.firstWhere((e) => e is T)) as T;
}

void main() {
  test('Host und Client tauschen Nachrichten über TCP aus', () async {
    final host = LanHost(port: 47493);
    await host.start();
    addTearDown(host.close);
    final client = LanClient();
    addTearDown(client.close);

    final joined = nextOf<LanJoined>(host.events);
    await client.connect('127.0.0.1', 47493);
    final peer = (await joined).peerId;

    final received = host.events
        .firstWhere((e) => e is LanMessage)
        .then((e) => (e as LanMessage).message);
    client.send(const NetMessage(NetType.join, {'name': 'Ben'}));
    final message = await received;
    expect(message.type, NetType.join);
    expect(message.data['name'], 'Ben');

    final answer = client.events.firstWhere((e) => e is LanMessage);
    host.send(peer, const NetMessage(NetType.welcome, {'id': 'x'}));
    final back = (await answer) as LanMessage;
    expect(back.message.data['id'], 'x');
  });

  test('Trennung wird gemeldet', () async {
    final host = LanHost(port: 47494);
    await host.start();
    addTearDown(host.close);
    final client = LanClient();
    final joined = nextOf<LanJoined>(host.events);
    await client.connect('127.0.0.1', 47494);
    await joined;
    final left = nextOf<LanLeft>(host.events);
    await client.close();
    await left.timeout(const Duration(seconds: 5));
  });

  test('Eine Verbindung übernimmt die Kennung eines Spielers', () async {
    final host = LanHost(port: 47495);
    await host.start();
    addTearDown(host.close);
    final first = LanClient();
    addTearDown(first.close);
    final joined = nextOf<LanJoined>(host.events);
    await first.connect('127.0.0.1', 47495);
    final connection = (await joined).peerId;

    host.adopt(connection, 'spieler-1');
    host.send('spieler-1', const NetMessage(NetType.welcome, {'id': 'x'}));
    final back =
        (await first.events.firstWhere((e) => e is LanMessage)) as LanMessage;
    expect(back.message.data['id'], 'x');

    // A new connection takes the same id; the old one is closed silently.
    final second = LanClient();
    addTearDown(second.close);
    final rejoined = nextOf<LanJoined>(host.events);
    await second.connect('127.0.0.1', 47495);
    final next = (await rejoined).peerId;
    final incoming = host.events.firstWhere((e) => e is LanMessage);
    second.send(const NetMessage(NetType.join, {'name': 'Ben'}));
    expect((await incoming as LanMessage).peerId, next);
    host.adopt(next, 'spieler-1');
    host.send('spieler-1', const NetMessage(NetType.verdict, {'qi': 1}));
    final got =
        (await second.events.firstWhere((e) => e is LanMessage)) as LanMessage;
    expect(got.message.type, NetType.verdict);
  });

  test('Die Ankündigung im Netz wird gelesen, Fremdes wird verworfen', () {
    final text = Announcement.encode(
      name: 'Ben',
      mode: 'duel',
      players: 1,
      maxPlayers: 2,
    );
    final host = Announcement.decode(text.codeUnits, '192.168.43.7');
    expect(host, isNotNull);
    expect(host!.address, '192.168.43.7');
    expect(host.port, lanDefaultPort);
    expect(host.name, 'Ben');
    expect(host.players, 1);
    expect(host.maxPlayers, 2);
    expect(
      Announcement.decode('{"app":"andere"}'.codeUnits, '1.2.3.4'),
      isNull,
    );
    expect(Announcement.decode([0xff, 0x00], '1.2.3.4'), isNull);
  });

  test('Die Browser-Seite wird ausgeliefert und nimmt Beitritte an', () async {
    final host = LanHost(port: 47496);
    await host.start();
    addTearDown(host.close);
    final web = WebHost(
      host: host,
      port: 47497,
      loadAsset: (name) => File('assets/web/$name').readAsString(),
    );
    await web.start();
    addTearDown(web.close);

    final page = await HttpClient().getUrl(
      Uri.parse('http://127.0.0.1:47497/'),
    );
    final response = await page.close();
    expect(response.statusCode, 200);
    final body = await response.transform(utf8.decoder).join();
    expect(body, contains('Quizzy'));

    final joined = nextOf<LanJoined>(host.events);
    final socket = await WebSocket.connect('ws://127.0.0.1:47497/ws');
    addTearDown(() => socket.close());
    await joined;
    final message = host.events.firstWhere((e) => e is LanMessage);
    socket.add('{"t":"join","d":{"name":"Mia"}}');
    final received = (await message) as LanMessage;
    expect(received.message.data['name'], 'Mia');
  });
}
