/// All numbers of the classic mode (plan section 5). Later modes can change
/// them.
class MatchConfig {
  const MatchConfig({
    this.randomQuestions = 4,
    this.categoryOptions = 4,
    this.jokerOptions = 4,
    this.pointsPerCorrect = 1,
    this.pointsPerJoker = 2,
    this.timeLimitSeconds = 20,
    this.betting = false,
  });

  /// Highest bet a player can set before a question (Wetteinsatz rule).
  static const int maxBet = 3;

  /// Wetteinsatz: before each question the player sets a bet of 1 to
  /// [maxBet]. A correct answer gives the bet as points (doubled for the
  /// Gegnerfrage), a wrong answer or a timeout takes it away.
  final bool betting;

  /// Shared random questions per player (both players get the same ones).
  final int randomQuestions;
  final int categoryOptions;
  final int jokerOptions;
  final int pointsPerCorrect;
  final int pointsPerJoker;

  /// `null` means no time limit.
  final int? timeLimitSeconds;

  /// Questions each player answers: the random ones plus one Gegnerfrage.
  int get questionsPerPlayer => randomQuestions + 1;

  /// A category needs at least the shared questions plus one joker option.
  int get minQuestionsPerCategory => randomQuestions + 1;

  /// With this many questions both players get distinct joker options.
  int get idealQuestionsPerCategory => randomQuestions + 2 * jokerOptions;

  MatchConfig copyWith({
    int? randomQuestions,
    int? categoryOptions,
    int? jokerOptions,
    int? pointsPerCorrect,
    int? pointsPerJoker,
    int? Function()? timeLimitSeconds,
    bool? betting,
  }) => MatchConfig(
    betting: betting ?? this.betting,
    randomQuestions: randomQuestions ?? this.randomQuestions,
    categoryOptions: categoryOptions ?? this.categoryOptions,
    jokerOptions: jokerOptions ?? this.jokerOptions,
    pointsPerCorrect: pointsPerCorrect ?? this.pointsPerCorrect,
    pointsPerJoker: pointsPerJoker ?? this.pointsPerJoker,
    timeLimitSeconds: timeLimitSeconds == null
        ? this.timeLimitSeconds
        : timeLimitSeconds(),
  );
}
