import 'dart:math';

import '../../data/models/question.dart';
import '../match/match_config.dart';
import '../match/match_state.dart';
import '../match/scoring.dart';
import '../pool/question_pool.dart';

/// Result of drawing a round on the host: the shared random questions and
/// the joker options of every player (keyed by player id).
class NetDraft {
  const NetDraft({
    required this.category,
    required this.shared,
    required this.options,
  });

  final PoolCategory category;
  final List<Question> shared;
  final Map<String, List<Question>> options;
}

/// Pure draw and scoring rules for networked matches (plan sections 5 and
/// 7.1). The host runs them; clients never draw.
abstract final class NetDraw {
  /// Picks up to [count] categories at random from the playable ones.
  static List<PoolCategory> pickOptions(
    List<PoolCategory> playable,
    int count,
    Random random,
  ) => ([...playable]..shuffle(random)).take(count).toList();

  /// Category options for every round of a tournament: [count] categories
  /// per round, each category used at most once while there are enough
  /// playable ones. Small pools repeat categories in later rounds.
  static List<List<PoolCategory>> roundOptions({
    required List<PoolCategory> playable,
    required int rounds,
    required int count,
    required Random random,
  }) {
    final used = <PoolCategory>{};
    final result = <List<PoolCategory>>[];
    for (var r = 0; r < rounds; r++) {
      final fresh = [...playable.where((c) => !used.contains(c))]
        ..shuffle(random);
      final pick = fresh.take(count).toList();
      if (pick.length < count) {
        final again = [...playable]..shuffle(random);
        for (final c in again) {
          if (pick.length >= count) break;
          if (!pick.contains(c)) pick.add(c);
        }
      }
      used.addAll(pick);
      result.add(pick);
    }
    return result;
  }

  /// Draws the shared questions and one list of joker options per player.
  /// The lists of different players do not overlap as long as the category
  /// is big enough; a small category may offer the same question twice.
  static NetDraft draw({
    required PoolCategory category,
    required List<String> playerIds,
    required MatchConfig config,
    required Random random,
  }) {
    final all = [...category.questions]..shuffle(random);
    final shared = all.take(config.randomQuestions).toList();
    // Schätzfragen are only played as shared questions: the Gegnerfrage
    // needs a quiz question with one correct answer.
    final rest = all
        .skip(config.randomQuestions)
        .where((q) => !q.isEstimate)
        .toList();
    final options = <String, List<Question>>{};
    for (var i = 0; i < playerIds.length; i++) {
      final count = min(config.jokerOptions, rest.length);
      options[playerIds[i]] = [
        for (var k = 0; k < count; k++)
          rest[(i * config.jokerOptions + k) % rest.length],
      ];
    }
    return NetDraft(category: category, shared: shared, options: options);
  }

  /// Every player's pick becomes the Gegnerfrage of the next player in seat
  /// order. With two players this is the classic "for the opponent" rule.
  static Map<String, Question> assignJokers(
    List<String> playerIds,
    Map<String, Question> picks,
  ) {
    final n = playerIds.length;
    return {
      for (var i = 0; i < n; i++) playerIds[(i + 1) % n]: picks[playerIds[i]]!,
    };
  }

  /// The questions of one player in display order: the shared ones first,
  /// the Gegnerfrage last. Answers are shuffled once per match.
  static List<PlayerQuestion> questionsFor({
    required List<Question> shared,
    required Question joker,
    required String categoryName,
    required Random random,
  }) => [
    for (final q in shared)
      _shuffle(q, categoryName, isJoker: false, random: random),
    _shuffle(joker, categoryName, isJoker: true, random: random),
  ];

  static PlayerQuestion _shuffle(
    Question q,
    String categoryName, {
    required bool isJoker,
    required Random random,
  }) {
    final shown = [...q.answers]..shuffle(random);
    return PlayerQuestion(
      question: q,
      categoryName: categoryName,
      shownAnswers: shown,
      correctIndex: shown.indexOf(q.correctAnswer),
      isJoker: isJoker,
    );
  }

  /// Seat indices ordered from first to last place: more points first, then
  /// less total time.
  static List<int> ranking(List<PlayerScore> scores, List<int> seats) {
    final order = [...seats]
      ..sort((a, b) {
        final byPoints = scores[b].points.compareTo(scores[a].points);
        if (byPoints != 0) return byPoints;
        return scores[a].totalTimeMs.compareTo(scores[b].totalTimeMs);
      });
    return order;
  }
}
