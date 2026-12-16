import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/domain/pool/play_memory.dart';

void main() {
  test('unused categories and questions report -1', () {
    final memory = PlayMemory();
    expect(memory.categoryLastUsed('geo'), -1);
    expect(memory.questionLastUsed('fp'), -1);
  });

  test('offered categories and shown questions are remembered', () {
    final memory = PlayMemory()
      ..markCategoriesOffered(['geo', 'musik'])
      ..markCategoryPlayed('geo')
      ..markQuestionsShown(['fp1']);
    expect(memory.categoryLastUsed('geo'), 1);
    expect(memory.categoryLastPlayed('geo'), 1);
    expect(memory.categoryLastPlayed('musik'), -1);
    expect(memory.questionLastUsed('fp1'), 1);
  });

  test('survives a JSON round trip', () {
    final memory = PlayMemory()
      ..markCategoriesOffered(['geo'])
      ..markCategoryPlayed('geo')
      ..markQuestionsShown(['fp']);
    final back = PlayMemory.fromJson(memory.toJson());
    expect(back.categoryLastPlayed('geo'), 1);
    expect(back.questionLastUsed('fp'), 1);
  });

  test('keeps at most maxQuestions and forgets the oldest', () {
    final memory = PlayMemory()..markCategoriesOffered(['geo']);
    memory.markQuestionsShown([
      for (var i = 0; i < PlayMemory.maxQuestions; i++) 'old$i',
    ]);
    memory
      ..markCategoriesOffered(['geo'])
      ..markQuestionsShown(['new']);
    expect(memory.questionLastUsed('new'), 2);
    final kept = (memory.toJson()['questions'] as Map).length;
    expect(kept, PlayMemory.maxQuestions);
  });
}
