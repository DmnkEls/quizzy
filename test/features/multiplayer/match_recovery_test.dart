import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/models/match_record.dart';
import 'package:quizzy/data/models/question_set.dart';
import 'package:quizzy/data/providers.dart';
import 'package:quizzy/data/storage/json_file_store.dart';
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

ProviderContainer _container(String prefix, Directory storage) =>
    ProviderContainer(
      overrides: [
        setsProvider.overrideWith(
          () => _FakeSets([
            questionSet(prefix, [category('Geo', 6, prefix: prefix)]),
          ]),
        ),
        historyProvider.overrideWith(() => _FakeHistory()),
        jsonFileStoreProvider.overrideWith(
          (ref) async => JsonFileStore(storage),
        ),
      ],
    );

Future<void> _waitFor(bool Function() ready, String what) async {
  for (var i = 0; i < 800; i++) {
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
) async {
  await _n(host).createRoom(name: 'Anna', mode: NetMode.duel, port: port);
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

Future<void> _answer(ProviderContainer c, int count) async {
  for (var i = 0; i < count; i++) {
    _n(c).answer(chosen: 0, timeMs: 500);
    await _waitFor(() => _s(c).correctIndex != null, 'Auflösung');
    _n(c).nextQuestion();
  }
}

void main() {
  late Directory hostDir;
  late Directory guestDir;

  setUp(() {
    hostDir = Directory.systemTemp.createTempSync('quizzy_host');
    guestDir = Directory.systemTemp.createTempSync('quizzy_guest');
  });

  tearDown(() {
    hostDir.deleteSync(recursive: true);
    guestDir.deleteSync(recursive: true);
  });

  test('Nach einem Neustart des Hosts geht das Duell weiter', () async {
    const port = 23131;
    final host = _container('H-', hostDir);
    final guest = _container('G-', guestDir);
    addTearDown(guest.dispose);
    await _toQuestions(host, guest, port);

    await _answer(host, 2);
    await _answer(guest, 1);
    // Saving runs in the background: wait until the file shows every answer,
    // not just that some earlier save exists.
    final file = File('${hostDir.path}/net/running_match.json');
    bool savedAllAnswers() {
      if (!file.existsSync()) return false;
      final raw = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final answered = (raw['room'] as Map)['answered'] as Map;
      final counts = {
        for (final e in answered.entries) e.key: (e.value as List).length,
      };
      return counts.values.any((n) => n == 2) &&
          counts.values.any((n) => n == 1);
    }

    await _waitFor(savedAllAnswers, 'Spielstand mit allen Antworten');

    // The host app is closed without leaving the match.
    host.dispose();
    await _waitFor(() => _s(guest).reconnecting, 'Gast merkt den Abbruch');
    await Future<void>.delayed(const Duration(milliseconds: 100));

    final restarted = _container('H-', hostDir);
    addTearDown(() {
      _n(restarted).leave();
      restarted.dispose();
    });
    final saved = await _n(restarted).savedMatch();
    expect(saved, isNotNull);
    expect(saved!.players, ['Anna', 'Ben']);
    expect(await _n(restarted).resumeSavedMatch(), isTrue);
    await _waitFor(
      () => _s(restarted).phase == NetPhase.playing,
      'Host ist wieder bei den Fragen',
    );
    expect(_s(restarted).questionIndex, 2);

    await _waitFor(
      () => !_s(guest).reconnecting && _s(guest).phase == NetPhase.playing,
      'Gast ist wieder im Spiel',
    );
    expect(_s(guest).questionIndex, 1);

    await _answer(restarted, 3);
    await _answer(guest, 4);
    await _waitFor(
      () =>
          _s(restarted).phase == NetPhase.finished &&
          _s(guest).phase == NetPhase.finished,
      'Ergebnis',
    );
    for (final state in [_s(restarted), _s(guest)]) {
      expect(state.answers.length, 2);
      expect(state.answers[0].length, 5);
      expect(state.answers[1].length, 5);
    }
    // A finished match is not offered again.
    expect(await _n(restarted).savedMatch(), isNull);
  });

  test('Der Host spielt ohne einen Spieler weiter, der gegangen ist', () async {
    const port = 23132;
    final host = _container('H-', hostDir);
    final guest = _container('G-', guestDir);
    addTearDown(() {
      _n(host).leave();
      host.dispose();
      guest.dispose();
    });
    await _toQuestions(host, guest, port);
    await _answer(guest, 2);

    _n(guest).leave();
    await _waitFor(() => _s(host).overdue.length == 1, 'Rückfrage beim Host');
    final away = _s(host).overdue.single;
    expect(away.name, 'Ben');
    expect(away.canContinue, isTrue);

    // Waiting longer hides the question until the grace time is over again.
    final grace = NetController.reconnectGrace;
    NetController.reconnectGrace = const Duration(milliseconds: 200);
    addTearDown(() => NetController.reconnectGrace = grace);
    _n(host).waitLonger(away.id);
    expect(_s(host).overdue, isEmpty);
    await _waitFor(
      () => _s(host).overdue.length == 1,
      'Rückfrage nach der Wartezeit',
    );

    await _answer(host, 5);
    await _waitFor(() => _s(host).phase == NetPhase.waitResults, 'Warten');
    await _n(host).continueWithout(away.id);
    expect(_s(host).overdue, isEmpty);
    await _waitFor(() => _s(host).phase == NetPhase.finished, 'Ergebnis');
    final answers = _s(host).answers;
    expect(answers[1].length, 5);
    expect(answers[1].where((a) => a.chosenIndex == null).length, 3);
  });
}
