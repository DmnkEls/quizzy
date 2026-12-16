import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/models/category.dart';
import 'package:quizzy/data/models/match_record.dart';
import 'package:quizzy/data/models/question.dart';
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

/// A category with quiz questions and Schätzfragen (all with the answer 3,7).
Category _mixed(String name, String prefix) => Category(
  id: name.toLowerCase(),
  name: name,
  icon: 'quiz',
  questions: [
    for (var i = 0; i < 5; i++) question('$prefix$name-$i'),
    for (var i = 0; i < 11; i++)
      Question(
        id: '$prefix$name-e$i',
        text: 'Schätzung $prefix$i?',
        answers: const ['3,7'],
        unit: 'Mio.',
      ),
  ],
);

void main() {
  test(
    'Schätzfragen im Duell: jede Schätzung hat genau einen Gewinner',
    () async {
      final hostContainer = _container([
        questionSet('host', [_mixed('Geo', 'H-'), _mixed('Musik', 'H-')]),
      ]);
      final clientContainer = _container([
        questionSet('client', [_mixed('Film', 'C-'), _mixed('Sport', 'C-')]),
      ]);
      addTearDown(() {
        hostContainer.dispose();
        clientContainer.dispose();
      });
      final host = hostContainer.read(netControllerProvider.notifier);
      final client = clientContainer.read(netControllerProvider.notifier);
      NetState hs() => hostContainer.read(netControllerProvider);
      NetState cs() => clientContainer.read(netControllerProvider);

      const port = 48303;
      await host.createRoom(name: 'Anna', mode: NetMode.duel, port: port);
      await client.joinRoom(name: 'Ben', address: '127.0.0.1', port: port);
      await _waitFor(
        () => hs().players.length == 2 && cs().phase == NetPhase.lobby,
        'Lobby',
      );
      for (var i = 0; i < 100 && hs().phase != NetPhase.chooseCategory; i++) {
        await host.startMatch();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await _waitFor(() => cs().phase == NetPhase.waitCategory, 'Warten');
      host.pickCategory(hs().categoryOptions.first.id);
      await _waitFor(
        () => hs().phase == NetPhase.joker && cs().phase == NetPhase.joker,
        'Gegnerfrage',
      );
      host.pickJoker(hs().jokerOptions.first.key);
      client.pickJoker(cs().jokerOptions.first.key);
      await _waitFor(
        () => hs().phase == NetPhase.playing && cs().phase == NetPhase.playing,
        'Spielstart',
      );

      Future<void> answerAll(
        NetController notifier,
        ProviderContainer container,
      ) async {
        NetState s() => container.read(netControllerProvider);
        for (var q = 0; q < 5; q++) {
          final question = s().questions[q];
          if (question.estimate) {
            // The same guess for both: equal distance, so the faster wins.
            notifier.answer(chosen: null, timeMs: 1000, value: 3.5);
          } else {
            notifier.answer(chosen: 0, timeMs: 1000);
          }
          await _waitFor(() => s().correctIndex != null, 'Auflösung');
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

      final hostAnswers = hs().answers;
      final clientAnswers = cs().answers;
      for (var p = 0; p < 2; p++) {
        for (var q = 0; q < 5; q++) {
          final a = hostAnswers[p][q];
          final b = clientAnswers[p][q];
          expect(a.isEstimate, b.isEstimate);
          if (!a.isEstimate) continue;
          expect(a.estimateWon, isNotNull, reason: 'resolved on the host');
          expect(b.estimateWon, a.estimateWon, reason: 'same result on both');
        }
      }
      // Per estimate question exactly one player wins the point. The shared
      // questions are random, so a match may have no Schätzfrage at all.
      for (var q = 0; q < 5; q++) {
        if (!hostAnswers[0][q].isEstimate) continue;
        final winners = [
          for (var p = 0; p < 2; p++) hostAnswers[p][q].estimateWon == true,
        ];
        expect(winners.where((w) => w).length, 1, reason: 'question $q');
      }
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
