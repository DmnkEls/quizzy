import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/models/match_record.dart';
import 'package:quizzy/data/repositories/history_repository.dart';
import 'package:quizzy/data/storage/json_file_store.dart';

MatchRecord _record(int i) => MatchRecord(
  id: 'm$i',
  playedAt: DateTime.utc(2026, 1, 1).add(Duration(minutes: i)),
  mode: MatchRecord.modeLocal,
  winnerName: 'Lena',
  results: const [
    PlayerResult(
      name: 'Dominik',
      correct: 3,
      wrong: 2,
      points: 3,
      totalTimeMs: 1,
    ),
    PlayerResult(name: 'Lena', correct: 4, wrong: 1, points: 5, totalTimeMs: 1),
  ],
);

void main() {
  late Directory dir;
  late HistoryRepository repo;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('quizzy_history');
    repo = HistoryRepository(JsonFileStore(dir));
  });

  tearDown(() => dir.delete(recursive: true));

  test('saves and loads newest first', () async {
    expect(await repo.load(), isEmpty);
    await repo.add(_record(1));
    await repo.add(_record(2));
    expect((await repo.load()).map((r) => r.id), ['m2', 'm1']);
  });

  test('keeps at most 200 entries', () async {
    for (var i = 0; i < 205; i++) {
      await repo.add(_record(i));
    }
    final all = await repo.load();
    expect(all, hasLength(200));
    expect(all.first.id, 'm204');
  });

  test('clear removes everything', () async {
    await repo.add(_record(1));
    await repo.clear();
    expect(await repo.load(), isEmpty);
  });
}
