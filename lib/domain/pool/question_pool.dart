import '../../core/utils/text_normalize.dart';
import '../../data/models/question.dart';
import '../../data/models/question_set.dart';

/// A category in the combined pool of all active sets.
class PoolCategory {
  const PoolCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.questions,
  });

  final String id;
  final String name;
  final String icon;
  final List<Question> questions;
}

/// Combines the active sets into one pool: categories with the same
/// [categoryKey] are merged and duplicate questions (same fingerprint)
/// appear only once (plan section 4.4).
class QuestionPool {
  const QuestionPool(this.categories);

  /// [includeEstimates] keeps Schätzfragen in the pool. Only the networked
  /// Duell and Party play them so far; the other modes leave them out.
  factory QuestionPool.fromSets(
    List<QuestionSet> sets, {
    bool includeEstimates = false,
  }) {
    final seen = <String>{};
    final byId = <String, PoolCategory>{};
    for (final set in sets.where((s) => s.enabled)) {
      for (final category in set.categories) {
        final id = categoryKey(category.name);
        final fresh = [
          for (final q in category.questions)
            if ((includeEstimates || !q.isEstimate) && seen.add(q.fingerprint))
              q,
        ];
        final existing = byId[id];
        byId[id] = existing == null
            ? PoolCategory(
                id: id,
                name: category.name,
                icon: category.icon,
                questions: fresh,
              )
            : PoolCategory(
                id: id,
                name: existing.name,
                icon: existing.icon,
                questions: [...existing.questions, ...fresh],
              );
      }
    }
    return QuestionPool(byId.values.toList());
  }

  final List<PoolCategory> categories;

  int get questionCount =>
      categories.fold(0, (sum, c) => sum + c.questions.length);

  /// Quiz questions decide: a Schätzfrage never replaces a quiz question
  /// for the Gegnerfrage.
  List<PoolCategory> playableCategories(int minQuestions) => categories
      .where(
        (c) => c.questions.where((q) => !q.isEstimate).length >= minQuestions,
      )
      .toList();

  PoolCategory? byId(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }
}
