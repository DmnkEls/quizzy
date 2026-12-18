import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/models/match_record.dart';
import 'package:quizzy/data/repositories/history_repository.dart';
import 'package:quizzy/data/repositories/set_repository.dart';
import 'package:quizzy/data/storage/json_file_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory dir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('quizzy_damaged');
  });

  tearDown(() => dir.delete(recursive: true));

  test('kaputte Set-Datei verbirgt die übrigen Sets nicht', () async {
    Directory('${dir.path}/sets').createSync();
    File('${dir.path}/sets/kaputt.json').writeAsStringSync('{ kaputt');
    File('${dir.path}/sets/leer.json').writeAsStringSync('{"id": 1}');
    final repo = SetRepository(
      store: JsonFileStore(dir),
      prefs: await SharedPreferences.getInstance(),
      loadDefaultJson: () => File('assets/sets/default_de.json').readAsString(),
    );

    final sets = await repo.loadAll();

    expect(sets.first.isDefault, isTrue);
    expect(sets, hasLength(1));
  });

  test(
    'kaputter Verlaufseintrag blockiert das Speichern neuer Matches nicht',
    () async {
      final store = JsonFileStore(dir);
      await store.write(HistoryRepository.path, [
        {'id': 'defekt'},
      ]);
      final history = HistoryRepository(store);

      expect(await history.load(), isEmpty);

      final record = MatchRecord(
        id: 'neu',
        playedAt: DateTime.utc(2026, 12, 16),
        mode: 'local',
        categoryName: 'Test',
        results: const [],
      );
      final saved = await history.add(record);

      expect(saved.map((r) => r.id), ['neu']);
    },
  );

  test('unlesbare history.json wird beiseitegelegt und stört nicht', () async {
    File('${dir.path}/${HistoryRepository.path}')
        .writeAsStringSync('[{ kaputt');
    final history = HistoryRepository(JsonFileStore(dir));

    expect(await history.load(), isEmpty);
    expect(
      File('${dir.path}/${HistoryRepository.path}.broken').existsSync(),
      isTrue,
    );

    final record = MatchRecord(
      id: 'neu',
      playedAt: DateTime.utc(2026, 12, 18),
      mode: 'local',
      categoryName: 'Test',
      results: const [],
    );
    expect((await history.add(record)).map((r) => r.id), ['neu']);
  });
}
