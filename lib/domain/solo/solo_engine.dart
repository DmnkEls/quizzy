import 'dart:math';

import '../../data/models/answered_question.dart';
import '../../data/models/match_record.dart';
import '../../data/models/question.dart';
import '../match/match_state.dart';
import '../pool/play_memory.dart';
import '../pool/question_pool.dart';

/// The single-player modes (plan section 4.9 and 10). They run on one device
/// and need no network.
enum SoloMode {
  single,
  blitz,
  survival;

  static SoloMode parse(String? raw) => switch (raw) {
    'blitz' => SoloMode.blitz,
    'survival' => SoloMode.survival,
    _ => SoloMode.single,
  };

  /// Mode name stored in the history.
  String get recordMode => switch (this) {
    SoloMode.single => MatchRecord.modeSolo,
    SoloMode.blitz => MatchRecord.modeBlitz,
    SoloMode.survival => MatchRecord.modeSurvival,
  };
}

/// Numbers of the solo modes.
abstract final class SoloRules {
  /// Questions of one Einzelspieler run.
  static const int singleQuestionCount = 10;

  /// Length of a Blitzrunde.
  static const int blitzSeconds = 60;

  /// Points taken for a wrong answer in the Blitzrunde.
  static const int blitzWrongPenalty = 1;

  /// Upper limit of questions drawn for the endless modes.
  static const int maxDeck = 300;

  /// Fewest questions a category needs for Einzelspieler.
  static const int minQuestions = 5;
}

/// A running solo run. [deck] holds all questions in order; [answers] has one
/// entry per answered question, so `answers[i]` belongs to `deck[i]`.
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

  final SoloMode mode;

  /// Only set for Einzelspieler.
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

/// Pure rules of the solo modes. Every method returns a new state.
///
/// Einzelspieler: 10 questions of one category. Blitzrunde: as many
/// questions as possible in 60 seconds, a wrong answer costs a point.
/// Survival: questions until the first wrong answer.
class SoloEngine {
  SoloEngine({Random? random, PlayMemory? memory})
    : random = random ?? Random(),
      memory = memory ?? PlayMemory();

  final Random random;
  final PlayMemory memory;

  SoloState start({
    required SoloMode mode,
    required QuestionPool pool,
    PoolCategory? category,
  }) {
    if (mode == SoloMode.single && category == null) {
      throw ArgumentError('Einzelspieler braucht eine Kategorie.');
    }
    final candidates = mode == SoloMode.single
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
    final count = mode == SoloMode.single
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
    required int chosenIndex,
    required int timeMs,
  }) {
    final q = s.current;
    if (q == null || s.finished || s.gameOver || s.currentAnswer != null) {
      return s;
    }
    final correct = chosenIndex == q.correctIndex;
    final answered = AnsweredQuestion(
      questionId: q.question.id,
      categoryName: q.categoryName,
      questionText: q.question.text,
      shownAnswers: q.shownAnswers,
      correctIndex: q.correctIndex,
      chosenIndex: chosenIndex,
      isJoker: false,
      timeMs: timeMs,
    );
    return s.copyWith(
      answers: [...s.answers, answered],
      gameOver: s.mode == SoloMode.survival && !correct,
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
  /// Einzelspieler and Survival count correct answers. Blitzrunde counts
  /// correct minus wrong answers.
  static SoloScore score(SoloMode mode, List<AnsweredQuestion> answers) {
    final correct = answers.where((a) => a.isCorrect).length;
    final wrong = answers.length - correct;
    return SoloScore(
      points: mode == SoloMode.blitz
          ? correct - wrong * SoloRules.blitzWrongPenalty
          : correct,
      correct: correct,
      wrong: wrong,
      totalTimeMs: answers.fold(0, (sum, a) => sum + a.timeMs),
    );
  }
}
