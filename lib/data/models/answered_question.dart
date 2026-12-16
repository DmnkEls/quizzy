import '../../core/utils/equality.dart';

/// One answered question inside a running match. Kept only until the result
/// screen is left; never written to the history (plan section 4.1).
class AnsweredQuestion {
  const AnsweredQuestion({
    required this.questionId,
    required this.categoryName,
    required this.questionText,
    required this.shownAnswers,
    required this.correctIndex,
    required this.chosenIndex,
    required this.isJoker,
    required this.timeMs,
    this.bet = 0,
  });

  factory AnsweredQuestion.fromJson(Map<String, dynamic> json) =>
      AnsweredQuestion(
        questionId: json['questionId'] as String,
        categoryName: json['categoryName'] as String,
        questionText: json['questionText'] as String,
        shownAnswers: List<String>.from(json['shownAnswers'] as List),
        correctIndex: (json['correctIndex'] as num).toInt(),
        chosenIndex: (json['chosenIndex'] as num?)?.toInt(),
        isJoker: json['isJoker'] as bool? ?? false,
        timeMs: (json['timeMs'] as num).toInt(),
        bet: (json['bet'] as num?)?.toInt() ?? 0,
      );

  final String questionId;
  final String categoryName;
  final String questionText;
  final List<String> shownAnswers;
  final int correctIndex;

  /// `null` means the time ran out.
  final int? chosenIndex;
  final bool isJoker;
  final int timeMs;

  /// Wetteinsatz of this question; 0 when the match has no betting.
  final int bet;

  bool get isCorrect => chosenIndex == correctIndex;

  Map<String, dynamic> toJson() => {
    'questionId': questionId,
    'categoryName': categoryName,
    'questionText': questionText,
    'shownAnswers': shownAnswers,
    'correctIndex': correctIndex,
    'chosenIndex': chosenIndex,
    'isJoker': isJoker,
    'timeMs': timeMs,
    'bet': bet,
  };

  @override
  bool operator ==(Object other) =>
      other is AnsweredQuestion &&
      other.questionId == questionId &&
      other.categoryName == categoryName &&
      other.questionText == questionText &&
      listEquals(other.shownAnswers, shownAnswers) &&
      other.correctIndex == correctIndex &&
      other.chosenIndex == chosenIndex &&
      other.isJoker == isJoker &&
      other.timeMs == timeMs &&
      other.bet == bet;

  @override
  int get hashCode => Object.hash(
    questionId,
    categoryName,
    questionText,
    Object.hashAll(shownAnswers),
    correctIndex,
    chosenIndex,
    isJoker,
    timeMs,
    bet,
  );
}
