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
        questionSet('x', [category('Geo', 40), category('Tier', 40)]),
      ]),
    ),
    historyProvider.overrideWith(() => _FakeHistory()),
  ],
);

Future<void> _waitFor(bool Function() ready, String what) async {
  final end = DateTime.now().add(const Duration(seconds: 20));
  while (DateTime.now().isBefore(end)) {
    if (ready()) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('Zeitüberschreitung: $what');
}

NetState _s(ProviderContainer c) => c.read(netControllerProvider);
NetController _n(ProviderContainer c) => c.read(netControllerProvider.notifier);

/// Plays a duel up to the first question on both devices.
Future<void> _toQuestions(
  ProviderContainer host,
  ProviderContainer guest,
  int port,
  NetRule rule,
) async {
  await _n(host)
      .createRoom(name: 'Anna', mode: NetMode.duel, rule: rule, port: port);
  await _n(guest).joinRoom(name: 'Ben', address: '127.0.0.1', port: port);
  await _waitFor(
    () => _s(host).players.length == 2 && _s(guest).phase == NetPhase.lobby,
    'Lobby',
  );
  for (var i = 0; i < 100 && _s(host).phase != NetPhase.chooseCategory; i++) {
    await _n(host).startMatch();
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  _n(host).pickCategory(_s(host).categoryOptions.first.id);
  await _waitFor(
    () => _s(host).phase == NetPhase.joker && _s(guest).phase == NetPhase.joker,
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
}

void main() {
  test('Survival: wer zuerst falsch antwortet, scheidet aus; das Duell endet, wenn alle ausgeschieden sind', () async {
    const port = 48331;
    final host = _container();
    final guest = _container();
    addTearDown(() {
      _n(host).leave();
      guest.dispose();
      host.dispose();
    });
    await _toQuestions(host, guest, port, NetRule.survival);
    expect(_s(host).questions.length, greaterThan(20));

    // A timeout counts as a wrong answer in Survival.
    _n(host).answer(chosen: null, timeMs: 500);
    _n(guest).answer(chosen: null, timeMs: 500);
    await _waitFor(
      () =>
          _s(host).phase == NetPhase.finished &&
          _s(guest).phase == NetPhase.finished,
      'Ende von Survival',
    );
  }, timeout: const Timeout(Duration(minutes: 1)));

  test('Wetteinsatz: falsche Antworten ziehen den Einsatz ab', () async {
    const port = 48332;
    final host = _container();
    final guest = _container();
    addTearDown(() {
      _n(host).leave();
      guest.dispose();
      host.dispose();
    });
    await _toQuestions(host, guest, port, NetRule.bet);

    // Every answer is a timeout and every bet is 2 points: each question
    // costs the bet, the Gegnerfrage too.
    for (final c in [host, guest]) {
      while (_s(c).phase == NetPhase.playing) {
        _n(c).answer(chosen: null, timeMs: 500, bet: 2);
        await _waitFor(() => _s(c).correctIndex != null, 'Auflösung');
        _n(c).nextQuestion();
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    }
    await _waitFor(() => _s(host).phase == NetPhase.finished, 'Ergebnis');
    expect(_s(host).scores[0].points, -2 * _s(host).questions.length);
  }, timeout: const Timeout(Duration(minutes: 1)));
}
