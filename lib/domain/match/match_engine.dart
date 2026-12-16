import 'dart:math';

import '../../data/models/answered_question.dart';
import '../../data/models/player.dart';
import '../../data/models/question.dart';
import 'estimate_judge.dart';
import '../pool/play_memory.dart';
import '../pool/question_pool.dart';
import 'match_config.dart';
import 'match_state.dart';

/// Pure game logic of the classic mode (plan section 5). Every method takes
/// a state and returns the next one. [random] is injectable for tests.
///
/// With a [memory] the engine prefers categories and questions that were
/// not used for the longest time and records what it used in it.
class MatchEngine {
  MatchEngine({
    this.config = const MatchConfig(),
    Random? random,
    PlayMemory? memory,
  }) : random = random ?? Random(),
       memory = memory ?? PlayMemory();

  final MatchConfig config;
  final Random random;
  final PlayMemory memory;

  /// Starts a match: [starter] picks one of up to 4 categories. Categories
  /// that were not played (and then not offered) for the longest time come
  /// first; among equals, those with enough questions for distinct joker
  /// options, then chance.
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
    final tie = {for (final c in playable) c: random.nextDouble()};
    final ranked = [...playable]
      ..sort((a, b) {
        final played = memory
            .categoryLastPlayed(a.id)
            .compareTo(memory.categoryLastPlayed(b.id));
        if (played != 0) return played;
        final offered = memory
            .categoryLastUsed(a.id)
            .compareTo(memory.categoryLastUsed(b.id));
        if (offered != 0) return offered;
        final ideal = (_isIdeal(a) ? 0 : 1).compareTo(_isIdeal(b) ? 0 : 1);
        if (ideal != 0) return ideal;
        return tie[a]!.compareTo(tie[b]!);
      });
    final options = ranked.take(config.categoryOptions).toList();
    memory.markCategoriesOffered(options.map((c) => c.id));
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
    // Fresh questions first, then the ones shown longest ago.
    final lastUsed = {
      for (final q in category.questions)
        q: memory.questionLastUsed(q.fingerprint),
    };
    final tie = {for (final q in category.questions) q: random.nextDouble()};
    final all = [...category.questions]
      ..sort((a, b) {
        final used = lastUsed[a]!.compareTo(lastUsed[b]!);
        return used != 0 ? used : tie[a]!.compareTo(tie[b]!);
      });
    final shared = all.take(config.randomQuestions).toList();
    // Schätzfragen are only shared questions: the Gegnerfrage is a quiz.
    final rest = all
        .skip(config.randomQuestions)
        .where((q) => !q.isEstimate)
        .toList();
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
    memory
      ..markCategoryPlayed(category.id)
      ..markQuestionsShown(
        [...shared, ...first, ...second].map((q) => q.fingerprint),
      );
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
    double? guess,
  }) {
    _expect(s, MatchPhase.answering);
    final question = s.currentQuestion;
    if (question == null || s.currentAnswer != null) return s;
    // With betting the question is only shown after the bet.
    if (config.betting && s.currentBet == null) return s;
    final index = s.questionIndex;
    final answered = AnsweredQuestion(
      questionId: question.question.id,
      categoryName: question.categoryName,
      questionText: question.question.text,
      shownAnswers: question.shownAnswers,
      correctIndex: question.correctIndex,
      chosenIndex: question.question.isEstimate ? null : chosenIndex,
      isJoker: question.isJoker,
      timeMs: timeMs,
      bet: config.betting ? s.currentBet! : 0,
      unit: question.question.unit,
      guess: question.question.isEstimate ? guess : null,
    );
    final answers = {
      ...s.answers,
      s.currentPlayer: [...s.answersOf(s.currentPlayer), answered],
    };
    return s.copyWith(answers: _settleEstimate(s, answers, index));
  }

  /// Once both players have answered a Schätzfrage, the closest guess gets
  /// the point (ties: the faster player). Only shared questions are
  /// comparable, so the Gegnerfrage is never settled this way.
  Map<int, List<AnsweredQuestion>> _settleEstimate(
    MatchState s,
    Map<int, List<AnsweredQuestion>> answers,
    int index,
  ) {
    if (s.players.length != 2) return answers;
    for (var p = 0; p < 2; p++) {
      if ((answers[p]?.length ?? 0) <= index) return answers;
    }
    final first = answers[0]![index];
    if (!first.isEstimate || answers[1]![index].isEstimate != true) {
      return answers;
    }
    final correct = s.questions[0]?[index].question.estimateValue;
    if (correct == null) return answers;
    final won = EstimateJudge.winners(
      correct: correct,
      guesses: [answers[0]![index].guess, answers[1]![index].guess],
      timesMs: [answers[0]![index].timeMs, answers[1]![index].timeMs],
    );
    return {
      for (final e in answers.entries)
        e.key: [
          for (var i = 0; i < e.value.length; i++)
            i == index
                ? e.value[i].copyWith(estimateWon: won[e.key])
                : e.value[i],
        ],
    };
  }

  /// Wetteinsatz: the current player sets the bet for the current question
  /// (1 to [MatchConfig.maxBet]). Only with [MatchConfig.betting].
  MatchState placeBet(MatchState s, int bet) {
    _expect(s, MatchPhase.answering);
    if (!config.betting ||
        s.currentQuestion == null ||
        s.currentBet != null ||
        bet < 1 ||
        bet > MatchConfig.maxBet) {
      return s;
    }
    final list = s.bets[s.currentPlayer] ?? const <int>[];
    return s.copyWith(
      bets: {
        ...s.bets,
        s.currentPlayer: [...list.take(s.questionIndex), bet],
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

  bool _isIdeal(PoolCategory c) =>
      c.questions.length >= config.idealQuestionsPerCategory;

  List<T> _shuffled<T>(List<T> list) => [...list]..shuffle(random);

  static void _expect(MatchState s, MatchPhase phase) {
    if (s.phase != phase) {
      throw StateError('Expected phase $phase but was ${s.phase}.');
    }
  }
}
