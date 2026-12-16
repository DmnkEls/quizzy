import '../../data/models/answered_question.dart';
import '../../data/models/player.dart';
import '../../data/models/question.dart';
import '../pool/question_pool.dart';
import 'match_config.dart';

/// Phases of a local match (plan section 1). In the local mode the phone is
/// handed over twice: after the first Gegnerfrage pick and after the first
/// player has answered.
enum MatchPhase { categoryPick, jokerPick, handover, answering, result }

/// A question as one player sees it: answers shuffled once per match.
class PlayerQuestion {
  const PlayerQuestion({
    required this.question,
    required this.categoryName,
    required this.shownAnswers,
    required this.correctIndex,
    required this.isJoker,
  });

  final Question question;
  final String categoryName;
  final List<String> shownAnswers;
  final int correctIndex;
  final bool isJoker;
}

/// Immutable state of a running match.
class MatchState {
  const MatchState({
    required this.config,
    required this.players,
    required this.starter,
    required this.phase,
    required this.currentPlayer,
    this.categoryOptions = const [],
    this.category,
    this.sharedQuestions = const [],
    this.jokerOptions = const {},
    this.jokerFor = const {},
    this.questions = const {},
    this.answers = const {},
    this.bets = const {},
    this.questionIndex = 0,
    this.afterHandover,
  });

  final MatchConfig config;
  final List<Player> players;

  /// Index of the player who picks the category.
  final int starter;
  final MatchPhase phase;

  /// Index of the player who holds the phone.
  final int currentPlayer;
  final List<PoolCategory> categoryOptions;
  final PoolCategory? category;
  final List<Question> sharedQuestions;

  /// Options a player (key) can pick from for the opponent.
  final Map<int, List<Question>> jokerOptions;

  /// Gegnerfrage each player (key) has to answer.
  final Map<int, Question> jokerFor;
  final Map<int, List<PlayerQuestion>> questions;
  final Map<int, List<AnsweredQuestion>> answers;

  /// Wetteinsatz per player (key): one bet per question, in question order.
  final Map<int, List<int>> bets;
  final int questionIndex;

  /// Phase that follows the handover screen.
  final MatchPhase? afterHandover;

  int get opponent => 1 - currentPlayer;
  Player get current => players[currentPlayer];
  Player get opponentPlayer => players[opponent];

  List<PlayerQuestion> get currentQuestions => questions[currentPlayer] ?? [];
  List<AnsweredQuestion> answersOf(int player) => answers[player] ?? const [];

  PlayerQuestion? get currentQuestion {
    final list = currentQuestions;
    return questionIndex < list.length ? list[questionIndex] : null;
  }

  /// Bet of the current player for the current question, `null` until it
  /// is set (only used with [MatchConfig.betting]).
  int? get currentBet {
    final list = bets[currentPlayer] ?? const <int>[];
    return questionIndex < list.length ? list[questionIndex] : null;
  }

  /// Answer of the current player to the current question, if given.
  AnsweredQuestion? get currentAnswer {
    final list = answersOf(currentPlayer);
    return questionIndex < list.length ? list[questionIndex] : null;
  }

  MatchState copyWith({
    MatchPhase? phase,
    int? currentPlayer,
    List<PoolCategory>? categoryOptions,
    PoolCategory? category,
    List<Question>? sharedQuestions,
    Map<int, List<Question>>? jokerOptions,
    Map<int, Question>? jokerFor,
    Map<int, List<PlayerQuestion>>? questions,
    Map<int, List<AnsweredQuestion>>? answers,
    Map<int, List<int>>? bets,
    int? questionIndex,
    MatchPhase? Function()? afterHandover,
  }) => MatchState(
    config: config,
    players: players,
    starter: starter,
    phase: phase ?? this.phase,
    currentPlayer: currentPlayer ?? this.currentPlayer,
    categoryOptions: categoryOptions ?? this.categoryOptions,
    category: category ?? this.category,
    sharedQuestions: sharedQuestions ?? this.sharedQuestions,
    jokerOptions: jokerOptions ?? this.jokerOptions,
    jokerFor: jokerFor ?? this.jokerFor,
    questions: questions ?? this.questions,
    answers: answers ?? this.answers,
    bets: bets ?? this.bets,
    questionIndex: questionIndex ?? this.questionIndex,
    afterHandover: afterHandover == null ? this.afterHandover : afterHandover(),
  );
}
