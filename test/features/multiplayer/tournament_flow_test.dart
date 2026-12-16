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
  for (var i = 0; i < 800; i++) {
    if (ready()) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('Zeitüberschreitung: $what');
}

void main() {
  test(
    'Turnier mit drei Geräten: drei Runden, Rundenende, Gesamtwertung',
    () async {
      final containers = [
        _container([
          questionSet('a', [
            for (final n in ['Geo', 'Musik', 'Film', 'Sport'])
              category(n, 12, prefix: 'A-'),
          ]),
        ]),
        _container([
          questionSet('b', [
            for (final n in ['Tiere', 'Küche', 'Technik', 'Natur'])
              category(n, 12, prefix: 'B-'),
          ]),
        ]),
        _container([
          questionSet('c', [
            for (final n in ['Kunst', 'Sprache', 'Geschichte', 'Mode'])
              category(n, 12, prefix: 'C-'),
          ]),
        ]),
      ];
      addTearDown(() {
        for (final c in containers) {
          c.dispose();
        }
      });
      final notifiers = [
        for (final c in containers) c.read(netControllerProvider.notifier),
      ];
      NetState state(int i) => containers[i].read(netControllerProvider);

      const port = 48301;
      await notifiers[0].createRoom(
        name: 'Anna',
        mode: NetMode.party,
        rule: NetRule.tournament,
        port: port,
      );
      expect(state(0).rule, NetRule.tournament);
      await notifiers[1].joinRoom(
        name: 'Ben',
        address: '127.0.0.1',
        port: port,
      );
      await notifiers[2].joinRoom(
        name: 'Cem',
        address: '127.0.0.1',
        port: port,
      );
      await _waitFor(
        () => state(0).players.length == 3 && state(2).phase == NetPhase.lobby,
        'Lobby',
      );

      for (
        var i = 0;
        i < 100 && state(0).phase != NetPhase.chooseCategory;
        i++
      ) {
        await notifiers[0].startMatch();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(state(0).phase, NetPhase.chooseCategory);

      for (var round = 0; round < NetRule.tournamentRounds; round++) {
        expect(state(0).round, round + 1);
        // The chooser rotates through the seats.
        final chooser = round % 3;
        await _waitFor(
          () => state(chooser).phase == NetPhase.chooseCategory,
          'Wahl Runde ${round + 1}',
        );
        final option = state(chooser).categoryOptions
            .firstWhere((o) => o.count >= 8);
        notifiers[chooser].pickCategory(option.id);

        await _waitFor(
          () =>
              [for (var i = 0; i < 3; i++) state(i).phase]
                  .every((p) => p == NetPhase.joker),
          'Gegnerfrage Runde ${round + 1}',
        );
        for (var i = 0; i < 3; i++) {
          notifiers[i].pickJoker(state(i).jokerOptions.first.key);
        }
        await _waitFor(
          () =>
              [for (var i = 0; i < 3; i++) state(i).phase]
                  .every((p) => p == NetPhase.playing),
          'Spielstart Runde ${round + 1}',
        );
        expect(state(0).questions.length, 5);

        Future<void> answerAll(int i) async {
          for (var q = 0; q < 5; q++) {
            notifiers[i].answer(chosen: 0, timeMs: 1000);
            await _waitFor(() => state(i).correctIndex != null, 'Auflösung');
            notifiers[i].nextQuestion();
          }
        }

        await Future.wait([for (var i = 0; i < 3; i++) answerAll(i)]);

        if (round < NetRule.tournamentRounds - 1) {
          await _waitFor(
            () =>
                [for (var i = 0; i < 3; i++) state(i).phase]
                    .every((p) => p == NetPhase.roundEnd),
            'Rundenende ${round + 1}',
          );
          expect(state(0).round, round + 1);
          expect(state(0).roundStandings.length, 3);
          notifiers[0].continueTournament();
        }
      }

      await _waitFor(
        () =>
            [for (var i = 0; i < 3; i++) state(i).phase]
                .every((p) => p == NetPhase.finished),
        'Ergebnis',
      );
      for (var i = 0; i < 3; i++) {
        expect(state(i).scores.length, 3);
        // Every player answered 5 questions per round.
        for (final answers in state(i).answers) {
          expect(answers.length, 5 * NetRule.tournamentRounds);
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test('Team-Modus: zwei Geräte, doppelte Bedenkzeit', () async {
    final containers = [
      _container([
        questionSet('a', [
          for (final n in ['Geo', 'Musik', 'Film', 'Sport'])
            category(n, 12, prefix: 'A-'),
        ]),
      ]),
      _container([
        questionSet('b', [
          for (final n in ['Tiere', 'Küche', 'Technik', 'Natur'])
            category(n, 12, prefix: 'B-'),
        ]),
      ]),
    ];
    addTearDown(() {
      for (final c in containers) {
        c.dispose();
      }
    });
    final host = containers[0].read(netControllerProvider.notifier);
    final guest = containers[1].read(netControllerProvider.notifier);
    NetState state(int i) => containers[i].read(netControllerProvider);

    const port = 48302;
    await host.createRoom(
      name: 'Team Rot',
      mode: NetMode.party,
      rule: NetRule.team,
      port: port,
    );
    await guest.joinRoom(name: 'Team Blau', address: '127.0.0.1', port: port);
    await _waitFor(
      () => state(0).players.length == 2 && state(1).phase == NetPhase.lobby,
      'Lobby',
    );
    for (var i = 0; i < 100 && state(0).phase != NetPhase.chooseCategory; i++) {
      await host.startMatch();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(state(0).phase, NetPhase.chooseCategory);
    expect(state(1).rule, NetRule.team);

    host.pickCategory(
      state(0).categoryOptions.firstWhere((o) => o.count >= 8).id,
    );
    await _waitFor(
      () =>
          state(0).phase == NetPhase.joker && state(1).phase == NetPhase.joker,
      'Gegnerfrage',
    );
    host.pickJoker(state(0).jokerOptions.first.key);
    guest.pickJoker(state(1).jokerOptions.first.key);
    await _waitFor(
      () =>
          state(0).phase == NetPhase.playing &&
          state(1).phase == NetPhase.playing,
      'Spielstart',
    );
    expect(state(0).limitSeconds, 40);
    expect(state(1).limitSeconds, 40);
  });
}
