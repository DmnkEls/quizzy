import '../../core/utils/equality.dart';
import '../../core/utils/text_normalize.dart';

/// A single quiz question. In storage `answers[0]` is always the correct one;
/// the UI shuffles them for display.
class Question {
  const Question({
    required this.id,
    required this.text,
    required this.answers,
    this.explanation,
    this.difficulty = 2,
  });

  factory Question.fromJson(Map<String, dynamic> json) => Question(
    id: json['id'] as String,
    text: json['text'] as String,
    answers: List<String>.from(json['answers'] as List),
    explanation: json['explanation'] as String?,
    difficulty: (json['difficulty'] as num?)?.toInt() ?? 2,
  );

  final String id;
  final String text;
  final List<String> answers;
  final String? explanation;
  final int difficulty;

  String get correctAnswer => answers.first;

  /// Used to find duplicates across sets (plan section 4.4).
  String get fingerprint => questionFingerprint(text, correctAnswer);

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'answers': answers,
    if (explanation != null) 'explanation': explanation,
    'difficulty': difficulty,
  };

  Question copyWith({
    String? id,
    String? text,
    List<String>? answers,
    String? explanation,
    int? difficulty,
  }) => Question(
    id: id ?? this.id,
    text: text ?? this.text,
    answers: answers ?? this.answers,
    explanation: explanation ?? this.explanation,
    difficulty: difficulty ?? this.difficulty,
  );

  @override
  bool operator ==(Object other) =>
      other is Question &&
      other.id == id &&
      other.text == text &&
      listEquals(other.answers, answers) &&
      other.explanation == explanation &&
      other.difficulty == difficulty;

  @override
  int get hashCode =>
      Object.hash(id, text, Object.hashAll(answers), explanation, difficulty);
}
