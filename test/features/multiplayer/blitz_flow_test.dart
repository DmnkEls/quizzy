import 'dart:async';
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

void main() {
  final originalDuration = NetRule.blitzDuration;
  tearDown(() => NetRule.blitzDuration = originalDuration);

  test(
    'Blitzrunde: nach Ablauf der Zeit endet das Duell, auch ohne Antworten',
    () async {
      // A short clock keeps the test fast; the real Blitzrunde has 60 seconds.
      NetRule.blitzDuration = const Duration(seconds: 2);
      const port = 48321;
      final host = _container();
      final guest = _container();
      addTearDown(() {
        _n(host).leave();
        guest.dispose();
        host.dispose();
      });

      await _n(host).createRoom(
        name: 'Anna',
        mode: NetMode.duel,
        rule: NetRule.blitz,
        port: port,
      );
      await _n(guest).joinRoom(name: 'Ben', address: '127.0.0.1', port: port);
      await _waitFor(
        () => _s(host).players.length == 2 && _s(guest).phase == NetPhase.lobby,
        'Lobby',
      );
      for (
        var i = 0;
        i < 100 && _s(host).phase != NetPhase.chooseCategory;
        i++
      ) {
        await _n(host).startMatch();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      _n(host).pickCategory(_s(host).categoryOptions.first.id);
      await _waitFor(
        () =>
            _s(host).phase == NetPhase.joker &&
            _s(guest).phase == NetPhase.joker,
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

      // Many more questions than the classic duel, and a clock that runs out.
      expect(_s(host).questions.length, greaterThan(20));
      expect(_s(host).limitSeconds, lessThanOrEqualTo(2));

      // Nobody answers: the clock ends the match on the host and the guest.
      await _waitFor(
        () =>
            _s(host).phase == NetPhase.finished &&
            _s(guest).phase == NetPhase.finished,
        'Ende der Blitzrunde',
      );
    },
    timeout: const Timeout(Duration(minutes: 1)),
  );
}
