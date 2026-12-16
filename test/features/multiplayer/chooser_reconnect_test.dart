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
        questionSet('x', [category('Geo', 12), category('Tier', 12)]),
      ]),
    ),
    historyProvider.overrideWith(() => _FakeHistory()),
  ],
);

Future<void> _waitFor(
  bool Function() ready,
  String what, {
  String Function()? describe,
}) async {
  final end = DateTime.now().add(const Duration(seconds: 20));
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

NetState _s(ProviderContainer c) => c.read(netControllerProvider);
NetController _n(ProviderContainer c) => c.read(netControllerProvider.notifier);

void main() {
  test('Der Mitspieler, der die Kategorie wählt, kann nach einem Abbruch weiterwählen', () async {
    const hostPort = 48311;
    const proxyPort = 48312;
    final host = _container();
    final guest = _container();
    addTearDown(() {
      _n(host).leave();
      guest.dispose();
      host.dispose();
    });
    await _n(host).createRoom(name: 'Anna', mode: NetMode.duel, port: hostPort);
    final proxy = await _TcpProxy.start(proxyPort, hostPort);
    addTearDown(proxy.close);

    await _n(guest)
        .joinRoom(name: 'Ben', address: '127.0.0.1', port: proxyPort);
    await _waitFor(
      () => _s(host).players.length == 2 && _s(guest).phase == NetPhase.lobby,
      'Lobby',
    );

    // First match: the host chooses, the guest plays it out.
    for (var i = 0; i < 100 && _s(host).phase != NetPhase.chooseCategory; i++) {
      await _n(host).startMatch();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    _n(host).pickCategory(_s(host).categoryOptions.first.id);
    await _waitFor(
      () =>
          _s(host).phase == NetPhase.joker && _s(guest).phase == NetPhase.joker,
      'Gegnerfrage',
    );
    _n(host).pickJoker(_s(host).jokerOptions.first.key);
    _n(guest).pickJoker(_s(guest).jokerOptions.first.key);
    await _waitFor(
      () =>
          _s(host).phase == NetPhase.playing &&
          _s(guest).phase == NetPhase.playing,
      'Fragen',
    );
    for (final c in [host, guest]) {
      while (_s(c).phase == NetPhase.playing) {
        _n(c).answer(chosen: 0, timeMs: 500);
        await _waitFor(() => _s(c).correctIndex != null, 'Auflösung');
        _n(c).nextQuestion();
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    }
    await _waitFor(
      () =>
          _s(host).phase == NetPhase.finished &&
          _s(guest).phase == NetPhase.finished,
      'Ergebnis',
    );

    // Rematch: the second match starts with the guest as chooser.
    _n(host).rematch();
    await _waitFor(
      () =>
          _s(host).phase == NetPhase.lobby && _s(guest).phase == NetPhase.lobby,
      'Lobby nach der Revanche',
    );
    for (var i = 0; i < 100 && _s(host).phase != NetPhase.chooseCategory; i++) {
      await _n(host).startMatch();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    await _waitFor(
      () => _s(guest).phase == NetPhase.chooseCategory,
      'Mitspieler wählt die Kategorie',
      describe: () => 'Gast: ${_s(guest).phase.name}',
    );

    // The chooser loses the connection while the choice is open.
    proxy.cutAll();
    await _waitFor(
      () =>
          !_s(guest).reconnecting &&
          _s(guest).phase == NetPhase.chooseCategory &&
          _s(guest).categoryOptions.isNotEmpty,
      'Gast wählt nach dem Abbruch erneut',
      describe: () =>
          'Gast: ${_s(guest).phase.name}, Fehler: "${_s(guest).error}"',
    );

    _n(guest).pickCategory(_s(guest).categoryOptions.first.id);
    await _waitFor(
      () => _s(host).phase != NetPhase.chooseCategory,
      'Host nimmt die Kategorie an',
      describe: () => 'Host: ${_s(host).phase.name}',
    );
  }, timeout: const Timeout(Duration(minutes: 2)));
}
