import 'dart:math';

import '../../data/models/answered_question.dart';
import '../../data/models/player.dart';
import '../../data/models/question.dart';
import '../pool/question_pool.dart';
import 'match_config.dart';
import 'match_state.dart';

/// Pure game logic of the classic mode (plan section 5). Every method takes
/// a state and returns the next one. [random] is injectable for tests.
class MatchEngine {
  MatchEngine({this.config = const MatchConfig(), Random? random})
    : random = random ?? Random();

  final MatchConfig config;
  final Random random;

  /// Starts a match: [starter] picks one of up to 4 random categories.
  /// Categories with enough questions for distinct joker options are
  /// preferred.
  MatchState start({
    required List<Player> players,
    required QuestionPool pool,
    int starter = 0,
  }) {
    if (players.length != 2) {
      throw ArgumentError('The local mode needs exactly two players.');
    }
    final playable = pool.playableCategories(config.minQuestionsPerCategory);
    if (playable.isEmpty) {
      throw StateError('No playable category in the pool.');
    }
    final ideal = playable
        .where((c) => c.questions.length >= config.idealQuestionsPerCategory)
        .toList();
    final rest = playable.where((c) => !ideal.contains(c)).toList();
    final options = [
      ..._shuffled(ideal),
      ..._shuffled(rest),
    ].take(config.categoryOptions).toList();
    return MatchState(
      config: config,
      players: players,
      starter: starter,
      phase: MatchPhase.categoryPick,
      currentPlayer: starter,
      categoryOptions: _shuffled(options),
    );
  }

  /// Draws the shared questions and both players' joker options.
  MatchState chooseCategory(MatchState s, String categoryId) {
    _expect(s, MatchPhase.categoryPick);
    final category = s.categoryOptions.firstWhere((c) => c.id == categoryId);
    final all = _shuffled(category.questions);
    final shared = all.take(config.randomQuestions).toList();
    final rest = all.skip(config.randomQuestions).toList();
    final first = rest.take(config.jokerOptions).toList();
    var second = rest
        .skip(config.jokerOptions)
        .take(config.jokerOptions)
        .toList();
    if (second.isEmpty) {
      // Small category: both players choose from the same remaining
      // questions.
      second = first;
    }
    final chooser = s.currentPlayer;
    return s.copyWith(
      phase: MatchPhase.jokerPick,
      category: category,
      sharedQuestions: shared,
      jokerOptions: {chooser: first, 1 - chooser: second},
    );
  }

  /// The current player picks the Gegnerfrage for the opponent.
  MatchState chooseJoker(MatchState s, String questionId) {
    _expect(s, MatchPhase.jokerPick);
    final options = s.jokerOptions[s.currentPlayer] ?? const <Question>[];
    final picked = options.firstWhere((q) => q.id == questionId);
    final jokerFor = {...s.jokerFor, s.opponent: picked};
    if (!jokerFor.containsKey(s.currentPlayer)) {
      return s.copyWith(
        jokerFor: jokerFor,
        phase: MatchPhase.handover,
        currentPlayer: s.opponent,
        afterHandover: () => MatchPhase.jokerPick,
      );
    }
    // Both picked: the player holding the phone answers first.
    return s.copyWith(
      jokerFor: jokerFor,
      questions: {
        for (var p = 0; p < s.players.length; p++)
          p: _buildQuestions(s, jokerFor[p]!),
      },
      phase: MatchPhase.answering,
      questionIndex: 0,
    );
  }

  /// Confirms the handover screen.
  MatchState confirmHandover(MatchState s) {
    _expect(s, MatchPhase.handover);
    return s.copyWith(
      phase: s.afterHandover ?? MatchPhase.answering,
      afterHandover: () => null,
      questionIndex: 0,
    );
  }

  /// Records the answer to the current question. [chosenIndex] `null`
  /// means the time ran out. A second answer to the same question is
  /// ignored (prevents double taps).
  MatchState answer(
    MatchState s, {
    required int? chosenIndex,
    required int timeMs,
  }) {
    _expect(s, MatchPhase.answering);
    final question = s.currentQuestion;
    if (question == null || s.currentAnswer != null) return s;
    final answered = AnsweredQuestion(
      questionId: question.question.id,
      categoryName: question.categoryName,
      questionText: question.question.text,
      shownAnswers: question.shownAnswers,
      correctIndex: question.correctIndex,
      chosenIndex: chosenIndex,
      isJoker: question.isJoker,
      timeMs: timeMs,
    );
    return s.copyWith(
      answers: {
        ...s.answers,
        s.currentPlayer: [...s.answersOf(s.currentPlayer), answered],
      },
    );
  }

  /// Moves on after the feedback of an answered question.
  MatchState next(MatchState s) {
    _expect(s, MatchPhase.answering);
    if (s.currentAnswer == null) return s;
    final nextIndex = s.questionIndex + 1;
    if (nextIndex < s.currentQuestions.length) {
      return s.copyWith(questionIndex: nextIndex);
    }
    final otherDone =
        s.answersOf(s.opponent).length >=
        (s.questions[s.opponent]?.length ?? 0);
    if (otherDone) return s.copyWith(phase: MatchPhase.result);
    return s.copyWith(
      phase: MatchPhase.handover,
      currentPlayer: s.opponent,
      questionIndex: 0,
      afterHandover: () => MatchPhase.answering,
    );
  }

  List<PlayerQuestion> _buildQuestions(MatchState s, Question joker) {
    final categoryName = s.category!.name;
    return [
      for (final q in s.sharedQuestions)
        _shuffle(q, categoryName, isJoker: false),
      _shuffle(joker, categoryName, isJoker: true),
    ];
  }

  PlayerQuestion _shuffle(
    Question q,
    String categoryName, {
    required bool isJoker,
  }) {
    final shown = _shuffled(q.answers);
    return PlayerQuestion(
      question: q,
      categoryName: categoryName,
      shownAnswers: shown,
      correctIndex: shown.indexOf(q.correctAnswer),
      isJoker: isJoker,
    );
  }

  List<T> _shuffled<T>(List<T> list) => [...list]..shuffle(random);

  static void _expect(MatchState s, MatchPhase phase) {
    if (s.phase != phase) {
      throw StateError('Expected phase $phase but was ${s.phase}.');
    }
  }
}
