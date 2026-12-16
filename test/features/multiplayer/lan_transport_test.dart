import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/features/multiplayer/transport/lan_transport.dart';
import 'package:quizzy/features/multiplayer/transport/net_message.dart';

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
}
