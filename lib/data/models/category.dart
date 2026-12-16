import '../../core/utils/equality.dart';
import 'question.dart';

/// A category with its questions. `icon` is one of [allowedIcons].
class Category {
  const Category({
    required this.id,
    required this.name,
    required this.icon,
    required this.questions,
  });

  factory Category.fromJson(Map<String, dynamic> json) => Category(
    id: json['id'] as String,
    name: json['name'] as String,
    icon: json['icon'] as String? ?? defaultIcon,
    questions: (json['questions'] as List)
        .map((q) => Question.fromJson(q as Map<String, dynamic>))
        .toList(),
  );

  static const String defaultIcon = 'quiz';

  /// Allowed icon names (plan section 4.3).
  static const List<String> allowedIcons = [
    'quiz',
    'public',
    'history_edu',
    'science',
    'sports_soccer',
    'movie',
    'music_note',
    'menu_book',
    'palette',
    'pets',
    'restaurant',
    'computer',
    'flag',
    'calculate',
    'theater_comedy',
    'star',
  ];

  final String id;
  final String name;
  final String icon;
  final List<Question> questions;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'icon': icon,
    'questions': questions.map((q) => q.toJson()).toList(),
  };

  Category copyWith({
    String? id,
    String? name,
    String? icon,
    List<Question>? questions,
  }) => Category(
    id: id ?? this.id,
    name: name ?? this.name,
    icon: icon ?? this.icon,
    questions: questions ?? this.questions,
  );

  @override
  bool operator ==(Object other) =>
      other is Category &&
      other.id == id &&
      other.name == name &&
      other.icon == icon &&
      listEquals(other.questions, questions);

  @override
  int get hashCode => Object.hash(id, name, icon, Object.hashAll(questions));
}
