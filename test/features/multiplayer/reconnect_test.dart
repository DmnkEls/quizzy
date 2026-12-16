import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/models/match_record.dart';
import 'package:quizzy/data/models/question_set.dart';
import 'package:quizzy/data/providers.dart';
import 'package:quizzy/features/multiplayer/multiplayer_controller.dart';

import '../../helpers/fixtures.dart';

class _FakeSets extends SetsNotifier {
  _FakeSets(this._sets);

  final List<QuestionSet> _sets;

  @override
  Future<List<QuestionSet>> build() async => _sets;
}

class _FakeHistory extends HistoryNotifier {
  @override
  Future<List<MatchRecord>> build() async => const [];

  @override
  Future<void> add(MatchRecord record) async {}
}

ProviderContainer _container() => ProviderContainer(
  overrides: [
    setsProvider.overrideWith(
      () => _FakeSets([
        questionSet('x', [category('Geo', 6)]),
      ]),
    ),
    historyProvider.overrideWith(() => _FakeHistory()),
  ],
);

Future<void> _waitFor(bool Function() ready, String what) async {
  for (var i = 0; i < 600; i++) {
    if (ready()) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('Zeitüberschreitung: $what');
}

/// Forwards TCP connections to the host and can cut all of them, as a
/// dropped Wi-Fi connection would.
class _TcpProxy {
  _TcpProxy._(this._server, this._target);

  final ServerSocket _server;
  final int _target;
  final List<(Socket, Socket)> _pairs = [];

  static Future<_TcpProxy> start(int port, int target) async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, port);
    final proxy = _TcpProxy._(server, target);
    server.listen(proxy._accept);
    return proxy;
  }

  Future<void> _accept(Socket client) async {
    client.done.catchError((Object _) {});
    final Socket upstream;
    try {
      upstream = await Socket.connect(InternetAddress.loopbackIPv4, _target);
    } on Object {
      client.destroy();
      return;
    }
    upstream.done.catchError((Object _) {});
    _pairs.add((client, upstream));
    client.listen(
      (data) => _safeWrite(upstream, data),
      onDone: upstream.destroy,
      onError: (Object _) => upstream.destroy(),
    );
    upstream.listen(
      (data) => _safeWrite(client, data),
      onDone: client.destroy,
      onError: (Object _) => client.destroy(),
    );
  }

  static void _safeWrite(Socket to, List<int> data) {
    try {
      to.add(data);
    } on Object {
      to.destroy();
    }
  }

  void cutAll() {
    for (final (client, upstream) in _pairs) {
      client.destroy();
      upstream.destroy();
    }
    _pairs.clear();
  }

  Future<void> close() async {
    cutAll();
    await _server.close();
  }
}

void main() {
  test(
    'Ein Spieler in der Lobby verbindet sich nach einem Abbruch neu',
    () async {
      final hostContainer = _container();
      final guestContainer = _container();
      addTearDown(() {
        hostContainer.dispose();
        guestContainer.dispose();
      });

      const hostPort = 39124;
      const proxyPort = 39123;
      final host = hostContainer.read(netControllerProvider.notifier);
      await host.createRoom(name: 'Host', mode: NetMode.duel, port: hostPort);
      addTearDown(
        () => hostContainer.read(netControllerProvider.notifier).leave(),
      );

      // Let the sockets settle after binding; a connect in the same event turn
      // was seen to be reset on Linux.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final proxy = await _TcpProxy.start(proxyPort, hostPort);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      addTearDown(proxy.close);

      final guest = guestContainer.read(netControllerProvider.notifier);
      await guest.joinRoom(name: 'Gast', address: '127.0.0.1', port: proxyPort);
      await _waitFor(
        () => hostContainer.read(netControllerProvider).players.length == 2,
        'Gast in der Lobby des Hosts',
      );

      proxy.cutAll();

      await _waitFor(
        () => guestContainer.read(netControllerProvider).reconnecting,
        'Verbindungsverlust beim Gast',
      );
      await _waitFor(() {
        final s = guestContainer.read(netControllerProvider);
        return !s.reconnecting && s.phase == NetPhase.lobby;
      }, 'Gast ist wieder in der Lobby');
      await _waitFor(
        () => hostContainer.read(netControllerProvider).players.length == 2,
        'Host sieht den Gast wieder',
      );
      expect(guestContainer.read(netControllerProvider).phase, NetPhase.lobby);
    },
  );
}
