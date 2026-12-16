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

Future<void> _waitFor(
  bool Function() ready,
  String what, {
  Duration limit = const Duration(seconds: 20),
  String Function()? describe,
}) async {
  final end = DateTime.now().add(limit);
  while (DateTime.now().isBefore(end)) {
    if (ready()) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('Zeitüberschreitung: $what ${describe?.call() ?? ''}');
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

      const hostPort = 23124;
      const proxyPort = 23123;
      final host = hostContainer.read(netControllerProvider.notifier);
      await host.createRoom(name: 'Host', mode: NetMode.duel, port: hostPort);
      addTearDown(
        () => hostContainer.read(netControllerProvider.notifier).leave(),
      );
      final proxy = await _TcpProxy.start(proxyPort, hostPort);
      addTearDown(proxy.close);

      final guest = guestContainer.read(netControllerProvider.notifier);
      await guest.joinRoom(name: 'Gast', address: '127.0.0.1', port: proxyPort);
      NetState gs() => guestContainer.read(netControllerProvider);
      String describe() {
        final g = gs();
        return '(Gast: ${g.phase.name}, neu verbinden: ${g.reconnecting}, '
            'Fehler: "${g.error}", Spieler beim Host: '
            '${hostContainer.read(netControllerProvider).players.length})';
      }

      await _waitFor(
        () =>
            hostContainer.read(netControllerProvider).players.length == 2 &&
            gs().phase == NetPhase.lobby &&
            gs().selfId.isNotEmpty,
        'Gast in der Lobby',
        describe: describe,
      );
      final firstId = gs().selfId;

      proxy.cutAll();

      // In the lobby the seat is given anew: a new id shows that the guest
      // noticed the cut (by the closed socket or, at the latest, by the
      // missing pings) and joined again.
      await _waitFor(
        () =>
            gs().selfId != firstId &&
            !gs().reconnecting &&
            gs().phase == NetPhase.lobby,
        'Gast ist nach dem Abbruch wieder in der Lobby',
        describe: describe,
      );
      await _waitFor(
        () => hostContainer.read(netControllerProvider).players.length == 2,
        'Host sieht den Gast wieder',
        describe: describe,
      );
      expect(guestContainer.read(netControllerProvider).phase, NetPhase.lobby);
    },
  );
}
