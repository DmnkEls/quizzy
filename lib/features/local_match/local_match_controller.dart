import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/id.dart';
import '../../data/models/match_record.dart';
import '../../data/models/player.dart';
import '../../data/providers.dart';
import '../../domain/match/match_config.dart';
import '../../domain/match/match_engine.dart';
import '../../domain/match/match_state.dart';
import '../../domain/match/scoring.dart';
import '../../domain/pool/play_memory.dart';
import '../../domain/pool/question_pool.dart';

/// The running local match, `null` when no match is active.
final localMatchControllerProvider =
    NotifierProvider<LocalMatchController, MatchState?>(
      LocalMatchController.new,
    );

/// Connects the [MatchEngine] with the UI. The timer itself runs in the
/// question screen (it pauses when the app goes to the background); the
/// controller only receives the measured time.
class LocalMatchController extends Notifier<MatchState?> {
  MatchEngine? _engine;
  QuestionPool? _pool;
  bool _saved = false;

  @override
  MatchState? build() => null;

  void start({
    required List<Player> players,
    required QuestionPool pool,
    MatchConfig config = const MatchConfig(),
    int starter = 0,
    Random? random,
    PlayMemory? memory,
  }) {
    _engine = MatchEngine(config: config, random: random, memory: memory);
    _pool = pool;
    _saved = false;
    state = _engine!.start(players: players, pool: pool, starter: starter);
    _saveMemory();
  }

  /// New match with the same players and sets; the other player starts.
  void rematch() {
    final s = state;
    final engine = _engine;
    final pool = _pool;
    if (s == null || engine == null || pool == null) return;
    _saved = false;
    state = engine.start(
      players: s.players,
      pool: pool,
      starter: 1 - s.starter,
    );
    _saveMemory();
  }

  void chooseCategory(String id) {
    _apply((e, s) => e.chooseCategory(s, id));
    _saveMemory();
  }

  void placeBet(int bet) => _apply((e, s) => e.placeBet(s, bet));

  void chooseJoker(String questionId) =>
      _apply((e, s) => e.chooseJoker(s, questionId));

  void confirmHandover() => _apply((e, s) => e.confirmHandover(s));

  void answer({
    required int? chosenIndex,
    required int timeMs,
    double? guess,
  }) => _apply(
    (e, s) =>
        e.answer(s, chosenIndex: chosenIndex, timeMs: timeMs, guess: guess),
  );

  void next() {
    _apply((e, s) => e.next(s));
    if (state?.phase == MatchPhase.result) _saveHistory();
  }

  void abort() {
    state = null;
    _engine = null;
    _pool = null;
  }

  MatchResult? get result {
    final s = state;
    return s == null || s.phase != MatchPhase.result ? null : Scoring.result(s);
  }

  void _apply(MatchState Function(MatchEngine, MatchState) step) {
    final s = state;
    final engine = _engine;
    if (s == null || engine == null) return;
    state = step(engine, s);
  }

  Future<void> _saveMemory() async {
    final memory = _engine?.memory;
    if (memory == null) return;
    try {
      final repo = await ref.read(playMemoryRepositoryProvider.future);
      await repo.save(memory);
    } on Object {
      // Not critical: the next match just has less to go on.
    }
  }

  Future<void> _saveHistory() async {
    final s = state;
    final result = this.result;
    if (_saved || s == null || result == null) return;
    _saved = true;
    final record = MatchRecord(
      id: newId(),
      playedAt: DateTime.now(),
      mode: MatchRecord.modeLocal,
      categoryName: s.category?.name,
      winnerName: result.winner == null ? null : s.players[result.winner!].name,
      results: [
        for (var p = 0; p < s.players.length; p++)
          PlayerResult(
            name: s.players[p].name,
            correct: result.scores[p].correct,
            wrong: result.scores[p].wrong,
            points: result.scores[p].points,
            totalTimeMs: result.scores[p].totalTimeMs,
          ),
      ],
    );
    await ref.read(historyProvider.notifier).add(record);
  }
}
