import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/models/category.dart';
import 'package:quizzy/data/models/question.dart';
import 'package:quizzy/data/models/question_set.dart';
import 'package:quizzy/data/repositories/set_repository.dart';
import 'package:quizzy/data/storage/json_file_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory dir;
  late SetRepository repo;

  Future<SetRepository> build() async => SetRepository(
    store: JsonFileStore(dir),
    prefs: await SharedPreferences.getInstance(),
    loadDefaultJson: () => File('assets/sets/default_de.json').readAsString(),
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('quizzy_repo');
    repo = await build();
  });

  tearDown(() => dir.delete(recursive: true));

  test('default set is loaded first and enabled', () async {
    final sets = await repo.loadAll();
    expect(sets.first.id, QuestionSet.defaultId);
    expect(sets.first.isDefault, isTrue);
    expect(sets.first.enabled, isTrue);
    expect(sets.first.questionCount, 3003);
  });

  test('default set can be disabled and stays disabled', () async {
    await repo.setEnabled(QuestionSet.defaultId, false);
    final fresh = await build();
    expect((await fresh.loadAll()).first.enabled, isFalse);
  });

  test(
    'own sets are saved, toggled and deleted; default is protected',
    () async {
      final own = QuestionSet(
        id: 'own1',
        name: 'Eigenes',
        createdAt: DateTime.utc(2026, 12, 14),
        categories: [
          Category(
            id: 'a',
            name: 'A',
            icon: 'quiz',
            questions: [
              for (var i = 0; i < 5; i++)
                Question(
                  id: 'q$i',
                  text: 'Frage $i',
                  answers: const ['1', '2', '3', '4'],
                ),
            ],
          ),
        ],
      );
      await repo.save(own);
      expect((await repo.loadAll()).map((s) => s.id), ['default', 'own1']);

      await repo.setEnabled('own1', false);
      expect((await repo.loadAll()).last.enabled, isFalse);

      await repo.delete('own1');
      expect(await repo.loadAll(), hasLength(1));
      expect(() => repo.delete(QuestionSet.defaultId), throwsStateError);
    },
  );
}
