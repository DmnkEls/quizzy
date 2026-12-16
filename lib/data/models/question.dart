import '../../core/utils/equality.dart';
import '../../core/utils/text_normalize.dart';

/// A single question. In storage `answers[0]` is always the correct one; the
/// UI shuffles them for display.
///
/// A quiz question has four answers to choose from. A Schätzfrage (estimate,
/// format version 2) has one answer, a number written with a comma, and a
/// [unit] that is shown next to the guess.
class Question {
  const Question({
    required this.id,
    required this.text,
    required this.answers,
    this.explanation,
    this.difficulty = 2,
    this.unit,
  });

  factory Question.fromJson(Map<String, dynamic> json) => Question(
    id: json['id'] as String,
    text: json['text'] as String,
    answers: List<String>.from(json['answers'] as List),
    explanation: json['explanation'] as String?,
    difficulty: (json['difficulty'] as num?)?.toInt() ?? 2,
    unit: json['unit'] as String?,
  );

  final String id;
  final String text;
  final List<String> answers;
  final String? explanation;
  final int difficulty;

  /// Unit of a Schätzfrage, e.g. „Mio. Einwohner“. `null` for quiz questions.
  final String? unit;

  String get correctAnswer => answers.first;

  /// A Schätzfrage: the player types a number instead of choosing.
  bool get isEstimate => unit != null;

  /// The correct number of a Schätzfrage (comma or dot as decimal mark).
  double? get estimateValue =>
      isEstimate ? double.tryParse(correctAnswer.replaceAll(',', '.')) : null;

  /// Used to find duplicates across sets (plan section 4.4).
  String get fingerprint => questionFingerprint(text, correctAnswer);

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'answers': answers,
    if (explanation != null) 'explanation': explanation,
    'difficulty': difficulty,
    if (unit != null) 'unit': unit,
  };

  Question copyWith({
    String? id,
    String? text,
    List<String>? answers,
    String? explanation,
    int? difficulty,
    String? unit,
  }) => Question(
    id: id ?? this.id,
    text: text ?? this.text,
    answers: answers ?? this.answers,
    explanation: explanation ?? this.explanation,
    difficulty: difficulty ?? this.difficulty,
    unit: unit ?? this.unit,
  );

  @override
  bool operator ==(Object other) =>
      other is Question &&
      other.id == id &&
      other.text == text &&
      listEquals(other.answers, answers) &&
      other.explanation == explanation &&
      other.difficulty == difficulty &&
      other.unit == unit;

  @override
  int get hashCode => Object.hash(
    id,
    text,
    Object.hashAll(answers),
    explanation,
    difficulty,
    unit,
  );
}
