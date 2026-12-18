import '../../core/utils/equality.dart';
import 'category.dart';

/// A named set of categories. The bundled default set has id [defaultId] and
/// can only be disabled, never deleted.
class QuestionSet {
  const QuestionSet({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.categories,
    this.description,
    this.isDefault = false,
    this.enabled = true,
  });

  factory QuestionSet.fromJson(Map<String, dynamic> json) => QuestionSet(
    id: json['id'] as String,
    name: json['name'] as String,
    description: json['description'] as String?,
    isDefault: json['isDefault'] as bool? ?? false,
    enabled: json['enabled'] as bool? ?? true,
    createdAt: DateTime.parse(json['createdAt'] as String),
    categories: (json['categories'] as List)
        .map((c) => Category.fromJson(c as Map<String, dynamic>))
        .toList(),
  );

  static const String defaultId = 'default';

  final String id;
  final String name;
  final String? description;
  final bool isDefault;
  final bool enabled;
  final DateTime createdAt;
  final List<Category> categories;

  int get questionCount =>
      categories.fold(0, (sum, c) => sum + c.questions.length);

  /// Schätzfragen (numeric questions with a unit) in this set.
  int get estimateCount => categories.fold(
    0,
    (sum, c) => sum + c.questions.where((q) => q.isEstimate).length,
  );

  /// Classic multiple-choice questions in this set.
  int get quizCount => questionCount - estimateCount;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (description != null) 'description': description,
    'isDefault': isDefault,
    'enabled': enabled,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'categories': categories.map((c) => c.toJson()).toList(),
  };

  QuestionSet copyWith({
    String? id,
    String? name,
    String? description,
    bool? isDefault,
    bool? enabled,
    DateTime? createdAt,
    List<Category>? categories,
  }) => QuestionSet(
    id: id ?? this.id,
    name: name ?? this.name,
    description: description ?? this.description,
    isDefault: isDefault ?? this.isDefault,
    enabled: enabled ?? this.enabled,
    createdAt: createdAt ?? this.createdAt,
    categories: categories ?? this.categories,
  );

  @override
  bool operator ==(Object other) =>
      other is QuestionSet &&
      other.id == id &&
      other.name == name &&
      other.description == description &&
      other.isDefault == isDefault &&
      other.enabled == enabled &&
      other.createdAt.isAtSameMomentAs(createdAt) &&
      listEquals(other.categories, categories);

  @override
  int get hashCode => Object.hash(
    id,
    name,
    description,
    isDefault,
    enabled,
    createdAt.millisecondsSinceEpoch,
    Object.hashAll(categories),
  );
}
