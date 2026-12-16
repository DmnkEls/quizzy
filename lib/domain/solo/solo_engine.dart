import 'dart:math';

import '../../data/models/answered_question.dart';
import '../match/estimate_judge.dart';
import '../../data/models/question.dart';
import '../match/match_state.dart';
import '../pool/play_memory.dart';
import '../pool/question_pool.dart';

/// The rule of a run (plan section 10). The player count is a separate
/// choice: solo, local for two, duel and party.
enum RunRule {
  classic,
  blitz,
  survival;

  static RunRule parse(String? raw) => switch (raw) {
    'blitz' => RunRule.blitz,
    'survival' => RunRule.survival,
    _ => RunRule.classic,
  };
}

/// Numbers of the solo modes.
abstract final class SoloRules {
  /// Questions of one classic solo run.
  static const int singleQuestionCount = 10;

  /// Length of a Blitzrunde.
  static const int blitzSeconds = 60;

  /// Points taken for a wrong answer in the Blitzrunde.
  static const int blitzWrongPenalty = 1;

  /// Upper limit of questions drawn for the endless modes.
  static const int maxDeck = 300;

  /// Fewest questions a category needs for the classic solo run.
  static const int minQuestions = 5;
}

/// A running solo run. [deck] holds all questions in order; [answers] has one
/// entry per answered question, so `answers[i]` belongs to `deck[i]`.
/// Starts a run over the same deck, so two players get the same questions.
SoloState sameDeckRun(SoloState previous) => SoloState(
  mode: previous.mode,
  deck: previous.deck,
  category: previous.category,
);

class SoloState {
  const SoloState({
    required this.mode,
    required this.deck,
    this.category,
    this.answers = const [],
    this.index = 0,
    this.gameOver = false,
    this.finished = false,
  });

  final RunRule mode;

  /// Only set for the classic solo run.
  final PoolCategory? category;
  final List<PlayerQuestion> deck;
  final List<AnsweredQuestion> answers;
  final int index;

  /// Survival: the first wrong answer ends the run after its feedback.
  final bool gameOver;

  /// The run is over; the result screen may be shown.
  final bool finished;

  PlayerQuestion? get current => index < deck.length ? deck[index] : null;

  /// Answer to the current question, `null` until it was answered.
  AnsweredQuestion? get currentAnswer =>
      index < answers.length ? answers[index] : null;

  SoloState copyWith({
    int? index,
    List<AnsweredQuestion>? answers,
    bool? gameOver,
    bool? finished,
  }) => SoloState(
    mode: mode,
    deck: deck,
    category: category,
    answers: answers ?? this.answers,
    index: index ?? this.index,
    gameOver: gameOver ?? this.gameOver,
    finished: finished ?? this.finished,
  );
}

/// Pure rules of the runs. Every method returns a new state.
///
/// Classic: 10 questions of one category. Blitzrunde: as many
/// questions as possible in 60 seconds, a wrong answer costs a point.
/// Survival: questions until the first wrong answer.
class SoloEngine {
  SoloEngine({Random? random, PlayMemory? memory})
    : random = random ?? Random(),
      memory = memory ?? PlayMemory();

  final Random random;
  final PlayMemory memory;

  SoloState start({
    required RunRule mode,
    required QuestionPool pool,
    PoolCategory? category,
  }) {
    if (mode == RunRule.classic && category == null) {
      throw ArgumentError('Der klassische Solomodus braucht eine Kategorie.');
    }
    final candidates = mode == RunRule.classic
        ? [for (final q in category!.questions) (q: q, name: category.name)]
        : [
            for (final c in pool.categories)
              for (final q in c.questions) (q: q, name: c.name),
          ];
    if (candidates.isEmpty) {
      throw StateError('No question in the pool.');
    }

    // Fresh questions first, then the ones shown longest ago.
    final tie = {for (final c in candidates) c.q: random.nextDouble()};
    final sorted = [...candidates]
      ..sort((a, b) {
        final used = memory
            .questionLastUsed(a.q.fingerprint)
            .compareTo(memory.questionLastUsed(b.q.fingerprint));
        return used != 0 ? used : tie[a.q]!.compareTo(tie[b.q]!);
      });
    final count = mode == RunRule.classic
        ? min(SoloRules.singleQuestionCount, sorted.length)
        : min(SoloRules.maxDeck, sorted.length);
    final chosen = sorted.take(count).toList()..shuffle(random);

    memory.markQuestionsShown(chosen.map((c) => c.q.fingerprint));
    if (category != null) memory.markCategoryPlayed(category.id);

    return SoloState(
      mode: mode,
      category: category,
      deck: [for (final c in chosen) _shuffle(c.q, c.name)],
    );
  }

  /// Records the answer to the current question. A second answer to the same
  /// question is ignored.
  SoloState answer(
    SoloState s, {
    int? chosenIndex,
    required int timeMs,
    double? guess,
  }) {
    final q = s.current;
    if (q == null || s.finished || s.gameOver || s.currentAnswer != null) {
      return s;
    }
    final estimate = q.question.estimateValue;
    final won = estimate == null
        ? null
        : guess != null && EstimateJudge.withinTolerance(guess, estimate);
    final correct = estimate != null
        ? won == true
        : chosenIndex == q.correctIndex;
    final answered = AnsweredQuestion(
      questionId: q.question.id,
      categoryName: q.categoryName,
      questionText: q.question.text,
      shownAnswers: q.shownAnswers,
      correctIndex: q.correctIndex,
      chosenIndex: estimate != null ? null : chosenIndex,
      isJoker: false,
      timeMs: timeMs,
      unit: q.question.unit,
      guess: estimate != null ? guess : null,
      estimateWon: won,
    );
    return s.copyWith(
      answers: [...s.answers, answered],
      gameOver: s.mode == RunRule.survival && !correct,
    );
  }

  /// Moves on after the feedback. The run ends when the deck is used up or
  /// after a lost Survival run.
  SoloState next(SoloState s) {
    if (s.finished || s.currentAnswer == null) return s;
    final nextIndex = s.index + 1;
    return s.copyWith(
      index: nextIndex,
      finished: s.gameOver || nextIndex >= s.deck.length,
    );
  }

  /// The Blitzrunde clock ran out. A question without an answer is dropped.
  SoloState endByTime(SoloState s) =>
      s.finished ? s : s.copyWith(finished: true);

  PlayerQuestion _shuffle(Question q, String categoryName) {
    final shown = [...q.answers]..shuffle(random);
    return PlayerQuestion(
      question: q,
      categoryName: categoryName,
      shownAnswers: shown,
      correctIndex: shown.indexOf(q.correctAnswer),
      isJoker: false,
    );
  }
}

/// Score of a finished solo run.
class SoloScore {
  const SoloScore({
    required this.points,
    required this.correct,
    required this.wrong,
    required this.totalTimeMs,
  });

  final int points;
  final int correct;
  final int wrong;
  final int totalTimeMs;
}

abstract final class SoloScoring {
  /// Classic and Survival count correct answers. Blitzrunde counts correct
  /// minus wrong answers.
  static SoloScore score(RunRule mode, List<AnsweredQuestion> answers) {
    final correct = answers.where((a) => a.isCorrect).length;
    final wrong = answers.length - correct;
    return SoloScore(
      points: mode == RunRule.blitz
          ? correct - wrong * SoloRules.blitzWrongPenalty
          : correct,
      correct: correct,
      wrong: wrong,
      totalTimeMs: answers.fold(0, (sum, a) => sum + a.timeMs),
    );
  }
}
