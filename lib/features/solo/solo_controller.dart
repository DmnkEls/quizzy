import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/id.dart';
import '../../data/models/match_record.dart';
import '../../data/providers.dart';
import '../../domain/pool/play_memory.dart';
import '../../domain/pool/question_pool.dart';
import '../../domain/solo/solo_engine.dart';

/// A session of solo-style runs: one run for each player, played one after
/// another on the same device. A solo session has one player.
class SoloSession {
  const SoloSession({
    required this.rule,
    required this.names,
    required this.runs,
    this.category,
  });

  final RunRule rule;
  final List<String> names;
  final PoolCategory? category;

  /// One run per player that has started, in player order.
  final List<SoloState> runs;

  bool get isSolo => names.length == 1;
  SoloState get run => runs.last;
  bool get runDone => run.finished;

  /// The phone has to be handed over before the next player can start.
  bool get needsHandover => runDone && runs.length < names.length;
  bool get allDone => runDone && runs.length == names.length;

  /// Name of the player who is about to start (after a handover).
  String get nextName => names[runs.length];

  /// Name of the player whose run is on screen right now.
  String get currentName => names[runs.length - 1];

  SoloSession copyWith({List<SoloState>? runs}) => SoloSession(
    rule: rule,
    names: names,
    runs: runs ?? this.runs,
    category: category,
  );
}

/// The running solo-style session, `null` when none is active.
final soloControllerProvider = NotifierProvider<SoloController, SoloSession?>(
  SoloController.new,
);

/// Connects the [SoloEngine] with the UI. Timers live in the game screen;
/// the controller receives answers and the time-up signal.
class SoloController extends Notifier<SoloSession?> {
  SoloEngine? _engine;
  bool _saved = false;

  @override
  SoloSession? build() => null;

  void start({
    required RunRule rule,
    required List<String> names,
    required QuestionPool pool,
    PoolCategory? category,
    PlayMemory? memory,
    Random? random,
  }) {
    _engine = SoloEngine(random: random, memory: memory);
    _saved = false;
    state = SoloSession(
      rule: rule,
      names: names,
      category: category,
      runs: [_engine!.start(mode: rule, pool: pool, category: category)],
    );
    _saveMemory();
  }

  /// After a handover: the next player gets the same deck as the first one.
  void startNextRun() {
    final s = state;
    if (s == null || !s.needsHandover) return;
    state = s.copyWith(runs: [...s.runs, sameDeckRun(s.runs.first)]);
  }

  void answer(int? chosenIndex, int timeMs, {double? guess}) => _applyRun(
    (e, r) =>
        e.answer(r, chosenIndex: chosenIndex, timeMs: timeMs, guess: guess),
  );

  void next() {
    _applyRun((e, r) => e.next(r));
    _saveIfDone();
  }

  void timeUp() {
    _applyRun((e, r) => e.endByTime(r));
    _saveIfDone();
  }

  void abort() {
    state = null;
    _engine = null;
  }

  void _applyRun(SoloState Function(SoloEngine, SoloState) step) {
    final s = state;
    final engine = _engine;
    if (s == null || engine == null) return;
    final runs = [...s.runs]..[s.runs.length - 1] = step(engine, s.run);
    state = s.copyWith(runs: runs);
  }

  void _saveIfDone() {
    if (state?.allDone == true) _saveHistory();
  }

  Future<void> _saveMemory() async {
    final memory = _engine?.memory;
    if (memory == null) return;
    try {
      final repo = await ref.read(playMemoryRepositoryProvider.future);
      await repo.save(memory);
    } on Object {
      // Not critical: the next run just has less to go on.
    }
  }

  Future<void> _saveHistory() async {
    final s = state;
    if (_saved || s == null || !s.allDone) return;
    _saved = true;
    final results = [
      for (var i = 0; i < s.names.length; i++)
        _resultOf(s.names[i], SoloScoring.score(s.rule, s.runs[i].answers)),
    ];
    String? winner;
    if (results.length == 2 && results[0].points != results[1].points) {
      winner = results[0].points > results[1].points
          ? results[0].name
          : results[1].name;
    }
    final record = MatchRecord(
      id: newId(),
      playedAt: DateTime.now(),
      mode: s.isSolo ? MatchRecord.modeSolo : MatchRecord.modeLocal,
      rule: s.rule.name,
      categoryName: s.category?.name,
      winnerName: winner,
      results: results,
    );
    await ref.read(historyProvider.notifier).add(record);
  }

  PlayerResult _resultOf(String name, SoloScore score) => PlayerResult(
    name: name,
    correct: score.correct,
    wrong: score.wrong,
    points: score.points,
    totalTimeMs: score.totalTimeMs,
  );
}

/// Best points of earlier solo runs with [rule]; for the classic run only
/// runs in [categoryName]. `null` if there is none.
int? bestSoloScore(
  List<MatchRecord> records,
  RunRule rule, {
  String? categoryName,
}) {
  int? best;
  for (final r in records) {
    if (r.mode != MatchRecord.modeSolo) continue;
    if (r.rule != rule.name) continue;
    if (categoryName != null && r.categoryName != categoryName) continue;
    for (final p in r.results) {
      if (best == null || p.points > best) best = p.points;
    }
  }
  return best;
}
