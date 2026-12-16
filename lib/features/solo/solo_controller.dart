import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../core/utils/id.dart';
import '../../data/models/match_record.dart';
import '../../data/providers.dart';
import '../../domain/pool/play_memory.dart';
import '../../domain/pool/question_pool.dart';
import '../../domain/solo/solo_engine.dart';

/// The running solo run, `null` when none is active.
final soloControllerProvider = NotifierProvider<SoloController, SoloState?>(
  SoloController.new,
);

/// Connects the [SoloEngine] with the UI. Timers live in the game screen;
/// the controller only receives answers and the time-up signal.
class SoloController extends Notifier<SoloState?> {
  SoloEngine? _engine;
  bool _saved = false;

  @override
  SoloState? build() => null;

  void start({
    required SoloMode mode,
    required QuestionPool pool,
    PoolCategory? category,
    PlayMemory? memory,
    Random? random,
  }) {
    _engine = SoloEngine(random: random, memory: memory);
    _saved = false;
    state = _engine!.start(mode: mode, pool: pool, category: category);
    _saveMemory();
  }

  void answer(int chosenIndex, int timeMs) =>
      _apply((e, s) => e.answer(s, chosenIndex: chosenIndex, timeMs: timeMs));

  void next() {
    _apply((e, s) => e.next(s));
    _saveIfFinished();
  }

  void timeUp() {
    _apply((e, s) => e.endByTime(s));
    _saveIfFinished();
  }

  void abort() {
    state = null;
    _engine = null;
  }

  void _apply(SoloState Function(SoloEngine, SoloState) step) {
    final s = state;
    final engine = _engine;
    if (s == null || engine == null) return;
    state = step(engine, s);
  }

  void _saveIfFinished() {
    if (state?.finished == true) _saveHistory();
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
    if (_saved || s == null || s.answers.isEmpty) return;
    _saved = true;
    final score = SoloScoring.score(s.mode, s.answers);
    final record = MatchRecord(
      id: newId(),
      playedAt: DateTime.now(),
      mode: s.mode.recordMode,
      categoryName: s.category?.name,
      results: [
        PlayerResult(
          name: S.soloYou,
          correct: score.correct,
          wrong: score.wrong,
          points: score.points,
          totalTimeMs: score.totalTimeMs,
        ),
      ],
    );
    await ref.read(historyProvider.notifier).add(record);
  }
}

/// Best points of earlier runs of [mode]; for Einzelspieler only runs in
/// [categoryName]. `null` if there is none.
int? bestSoloScore(
  List<MatchRecord> records,
  SoloMode mode, {
  String? categoryName,
}) {
  int? best;
  for (final r in records) {
    if (r.mode != mode.recordMode) continue;
    if (categoryName != null && r.categoryName != categoryName) continue;
    for (final p in r.results) {
      if (best == null || p.points > best) best = p.points;
    }
  }
  return best;
}
