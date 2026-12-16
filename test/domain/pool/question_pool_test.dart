import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/models/category.dart';
import 'package:quizzy/domain/pool/question_pool.dart';

import '../../helpers/fixtures.dart';

void main() {
  test('categories with the same normalized name are merged', () {
    final pool = QuestionPool.fromSets([
      questionSet('a', [category('Geografie', 5, prefix: 'a')]),
      questionSet('b', [category('geografie', 5, prefix: 'b')]),
    ]);
    expect(pool.categories, hasLength(1));
    expect(pool.categories.single.questions, hasLength(10));
  });

  test('categories differing only in wording or order are merged', () {
    final pool = QuestionPool.fromSets([
      questionSet('a', [category('Wissenschaft & Natur', 5, prefix: 'a')]),
      questionSet('b', [category('Natur und Wissenschaft', 5, prefix: 'b')]),
    ]);
    expect(pool.categories, hasLength(1));
    expect(pool.categories.single.questions, hasLength(10));
  });

  test('duplicate questions appear once', () {
    final dup = question('x', text: 'Gleiche Frage');
    final pool = QuestionPool.fromSets([
      questionSet('a', [
        Category(id: 'g', name: 'Geo', icon: 'quiz', questions: [dup]),
      ]),
      questionSet('b', [
        Category(
          id: 'g',
          name: 'Geo',
          icon: 'quiz',
          questions: [dup.copyWith(id: 'y', text: 'gleiche frage!')],
        ),
      ]),
    ]);
    expect(pool.questionCount, 1);
  });

  test('disabled sets are ignored', () {
    final pool = QuestionPool.fromSets([
      questionSet('a', [category('Geo', 6)]),
      questionSet('b', [category('Sport', 6)], enabled: false),
    ]);
    expect(pool.categories.map((c) => c.name), ['Geo']);
  });

  test('playableCategories filters by size', () {
    final pool = QuestionPool.fromSets([
      questionSet('a', [category('Klein', 4), category('Groß', 12)]),
    ]);
    expect(pool.playableCategories(5).map((c) => c.name), ['Groß']);
  });
}
