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

ProviderContainer _container(List<QuestionSet> sets) => ProviderContainer(
  overrides: [
    setsProvider.overrideWith(() => _FakeSets(sets)),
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

void main() {
  test(
    'Duell über das lokale Netzwerk, von der Lobby bis zur Auswertung',
    () async {
      // Each device has its own sets, so the host has to ask for texts.
      final hostContainer = _container([
        questionSet('host', [
          category('Geo', 6, prefix: 'H-'),
          category('Musik', 6, prefix: 'H-'),
        ]),
      ]);
      final clientContainer = _container([
        questionSet('client', [
          category('Geo', 6, prefix: 'C-'),
          category('Film', 6, prefix: 'C-'),
        ]),
      ]);
      addTearDown(() {
        hostContainer.dispose();
        clientContainer.dispose();
      });
      final host = hostContainer.read(netControllerProvider.notifier);
      final client = clientContainer.read(netControllerProvider.notifier);
      NetState hs() => hostContainer.read(netControllerProvider);
      NetState cs() => clientContainer.read(netControllerProvider);

      const port = 47491;
      await host.createRoom(name: 'Anna', mode: NetMode.duel, port: port);
      expect(hs().phase, NetPhase.lobby);
      expect(hs().isHost, isTrue);

      await client.joinRoom(name: 'Ben', address: '127.0.0.1', port: port);
      await _waitFor(
        () => hs().players.length == 2 && cs().phase == NetPhase.lobby,
        'Lobby',
      );

      // Start once the client has sent its sets.
      for (var i = 0; i < 100 && hs().phase != NetPhase.chooseCategory; i++) {
        await host.startMatch();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(hs().phase, NetPhase.chooseCategory);
      await _waitFor(() => cs().phase == NetPhase.waitCategory, 'Warten');
      expect(cs().chooserName, 'Anna');

      final options = hs().categoryOptions;
      expect(options, isNotEmpty);
      // A category with 12 questions leaves enough for 4 options per player.
      host.pickCategory(options.firstWhere((o) => o.count >= 8).id);
      await _waitFor(
        () => hs().phase == NetPhase.joker && cs().phase == NetPhase.joker,
        'Gegnerfrage',
      );
      expect(hs().jokerOptions.length, 4);
      expect(cs().jokerOptions.length, 4);
      expect(hs().targetName, 'Ben');
      expect(cs().targetName, 'Anna');

      host.pickJoker(hs().jokerOptions.first.key);
      client.pickJoker(cs().jokerOptions.first.key);
      await _waitFor(
        () => hs().phase == NetPhase.playing && cs().phase == NetPhase.playing,
        'Spielstart',
      );
      expect(hs().questions.length, 5);
      expect(cs().questions.length, 5);
      expect(hs().questions.last.joker, isTrue);
      expect(cs().questions.first.joker, isFalse);

      Future<void> answerAll(
        NetController notifier,
        ProviderContainer container,
      ) async {
        for (var q = 0; q < 5; q++) {
          notifier.answer(chosen: 0, timeMs: 1000);
          await _waitFor(
            () => container.read(netControllerProvider).correctIndex != null,
            'Auflösung',
          );
          notifier.nextQuestion();
        }
      }

      await Future.wait([
        answerAll(host, hostContainer),
        answerAll(client, clientContainer),
      ]);
      await _waitFor(
        () =>
            hs().phase == NetPhase.finished && cs().phase == NetPhase.finished,
        'Ergebnis',
      );

      for (final state in [hs(), cs()]) {
        expect(state.scores.length, 2);
        expect(state.answers.length, 2);
        expect(state.answers[0].length, 5);
        expect(state.answers[1].length, 5);
        for (final score in state.scores) {
          expect(score.correct + score.wrong, 5);
        }
        expect(state.answers[0].last.isJoker, isTrue);
      }
      expect(cs().scores[0].points, hs().scores[0].points);
      expect(cs().scores[1].points, hs().scores[1].points);
      expect(cs().winner, hs().winner);
      expect(hs().ranking.length, 2);

      // Revanche: back to the lobby with the same players, then a new match.
      host.rematch();
      await _waitFor(
        () => hs().phase == NetPhase.lobby && cs().phase == NetPhase.lobby,
        'Revanche-Lobby',
      );
      expect(hs().players.length, 2);
      for (var i = 0; i < 100 && cs().phase != NetPhase.chooseCategory; i++) {
        await host.startMatch();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      // The choice alternates: in the Revanche the client picks the category.
      expect(cs().phase, NetPhase.chooseCategory);
      await _waitFor(() => hs().phase == NetPhase.waitCategory, 'Revanche');
    },
  );
}
