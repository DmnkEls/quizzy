import '../../core/strings.dart';
import '../../core/utils/text_normalize.dart';
import '../models/category.dart';
import '../models/question.dart';
import '../models/question_set.dart';

/// Outcome of validating an imported set. [set] is `null` when [errors] is
/// not empty.
class ValidationResult {
  const ValidationResult({
    required this.errors,
    required this.warnings,
    this.set,
  });

  final List<String> errors;
  final List<String> warnings;
  final QuestionSet? set;

  bool get isValid => errors.isEmpty && set != null;
}

/// Checks the import format from plan section 4.2 against the rules in 4.3
/// and converts it into the internal model. Structural problems are errors;
/// single broken questions are dropped with a warning.
final RegExp _whitespace = RegExp(r'\s+');

class SetValidator {
  const SetValidator();

  static const int maxSetName = 40;
  static const int maxCategoryName = 30;
  static const int maxQuestion = 200;
  static const int maxAnswer = 60;
  static const int minQuestionsPerCategory = 5;

  ValidationResult validate(
    Object? json, {
    required String id,
    required DateTime createdAt,
    bool isDefault = false,
  }) {
    final errors = <String>[];
    final warnings = <String>[];

    if (json is! Map<String, dynamic>) {
      return const ValidationResult(errors: [S.importErrorJson], warnings: []);
    }
    // Version 1: quiz questions only. Version 2 also allows Schätzfragen
    // (`"type": "estimate"`).
    final version = json['version'];
    if (json['format'] != 'quizzy-set' || (version != 1 && version != 2)) {
      return const ValidationResult(
        errors: [S.importErrorFormat],
        warnings: [],
      );
    }
    final name = _string(json['name']);
    if (name == null || name.length > maxSetName) {
      errors.add(S.importErrorName);
    }
    final rawCategories = json['categories'];
    if (rawCategories is! List || rawCategories.isEmpty) {
      errors.add(S.importErrorNoCategories);
      return ValidationResult(errors: errors, warnings: warnings);
    }

    final seen = <String>{};
    var duplicates = 0;
    final categories = <Category>[];
    for (var c = 0; c < rawCategories.length; c++) {
      final raw = rawCategories[c];
      final catName = raw is Map ? _string(raw['name']) : null;
      if (raw is! Map || catName == null || catName.length > maxCategoryName) {
        errors.add(S.importErrorCategoryName(c + 1));
        continue;
      }
      var icon = _string(raw['icon']) ?? Category.defaultIcon;
      if (!Category.allowedIcons.contains(icon)) {
        warnings.add(S.importUnknownIcon(catName, icon));
        icon = Category.defaultIcon;
      }
      final rawQuestions = raw['questions'] is List
          ? raw['questions'] as List
          : const [];
      final questions = <Question>[];
      for (var q = 0; q < rawQuestions.length; q++) {
        final question = _question(
          rawQuestions[q],
          catName,
          q + 1,
          warnings,
          allowEstimates: version == 2,
        );
        if (question == null) continue;
        if (!seen.add(question.fingerprint)) {
          duplicates++;
          continue;
        }
        questions.add(question);
      }
      if (questions.length < minQuestionsPerCategory) {
        warnings.add(S.importCategoryTooSmall(catName, questions.length));
        continue;
      }
      categories.add(
        Category(
          id: slugify(catName),
          name: catName,
          icon: icon,
          questions: questions,
        ),
      );
    }

    if (duplicates > 0) warnings.add(S.importDuplicatesRemoved(duplicates));
    if (errors.isEmpty && categories.isEmpty) {
      errors.add(S.importErrorNoPlayableCategory);
    }
    if (errors.isNotEmpty) {
      return ValidationResult(errors: errors, warnings: warnings);
    }
    return ValidationResult(
      errors: errors,
      warnings: warnings,
      set: QuestionSet(
        id: id,
        name: name!,
        description: _string(json['description']),
        isDefault: isDefault,
        createdAt: createdAt,
        categories: _mergeSameNames(categories),
      ),
    );
  }

  Question? _question(
    Object? raw,
    String category,
    int index,
    List<String> warnings, {
    bool allowEstimates = false,
  }) {
    if (raw is! Map) {
      warnings.add(S.importQuestionInvalidText(category, index));
      return null;
    }
    final text = _string(raw['question']);
    if (text == null || text.length > maxQuestion) {
      warnings.add(S.importQuestionInvalidText(category, index));
      return null;
    }
    final type = raw['type'] ?? 'quiz';
    if (type == 'estimate') {
      if (!allowEstimates) {
        warnings.add(S.importEstimateNeedsVersion(_short(text)));
        return null;
      }
      return _estimate(raw, text, warnings);
    }
    if (type != 'quiz') {
      warnings.add(S.importQuestionType(_short(text)));
      return null;
    }
    final correct = _string(raw['correct']);
    final rawWrong = raw['wrong'];
    final wrong = rawWrong is List
        ? rawWrong.map(_string).whereType<String>().toList()
        : <String>[];
    final answers = [?correct, ...wrong];
    final distinct = answers.map(_answerKey).toSet();
    if (correct == null ||
        rawWrong is! List ||
        rawWrong.length != 3 ||
        wrong.length != 3 ||
        distinct.length != 4) {
      warnings.add(S.importQuestionAnswers(_short(text)));
      return null;
    }
    if (answers.any((a) => a.length > maxAnswer)) {
      warnings.add(S.importLongAnswer(_short(text)));
    }
    final rawDifficulty = raw['difficulty'];
    var difficulty = 2;
    if (rawDifficulty is int && rawDifficulty >= 1 && rawDifficulty <= 3) {
      difficulty = rawDifficulty;
    } else {
      warnings.add(S.importDifficultyFallback(_short(text)));
    }
    final fingerprint = questionFingerprint(text, correct);
    return Question(
      id: fingerprint.substring(0, 16),
      text: text,
      answers: answers,
      explanation: _string(raw['explanation']),
      difficulty: difficulty,
    );
  }

  /// A Schätzfrage: one numeric answer and a unit. A comma or a dot is
  /// accepted as decimal mark; the stored answer uses a comma.
  Question? _estimate(Map raw, String text, List<String> warnings) {
    final rawAnswer = raw['answer'];
    final number = switch (rawAnswer) {
      num() => rawAnswer.toDouble(),
      String() => double.tryParse(rawAnswer.trim().replaceAll(',', '.')),
      _ => null,
    };
    final unit = _string(raw['unit']);
    if (number == null || !number.isFinite) {
      warnings.add(S.importEstimateAnswer(_short(text)));
      return null;
    }
    if (unit == null || unit.length > maxUnit) {
      warnings.add(S.importEstimateUnit(_short(text)));
      return null;
    }
    final display = _formatNumber(number);
    final rawDifficulty = raw['difficulty'];
    var difficulty = 2;
    if (rawDifficulty is int && rawDifficulty >= 1 && rawDifficulty <= 3) {
      difficulty = rawDifficulty;
    } else {
      warnings.add(S.importDifficultyFallback(_short(text)));
    }
    return Question(
      id: questionFingerprint(text, display).substring(0, 16),
      text: text,
      answers: [display],
      explanation: _string(raw['explanation']),
      difficulty: difficulty,
      unit: unit,
    );
  }

  static const int maxUnit = 20;

  /// Decimal comma, without trailing zeros: 3.70 → „3,7“, 12 → „12“.
  static String _formatNumber(double value) {
    var text = value.toStringAsFixed(6);
    text = text.replaceFirst(RegExp(r'0+$'), '');
    text = text.replaceFirst(RegExp(r'\.$'), '');
    return text.replaceAll('.', ',');
  }

  /// Categories with the same normalized name are merged into one.
  List<Category> _mergeSameNames(List<Category> categories) {
    final byId = <String, Category>{};
    for (final c in categories) {
      final key = categoryKey(c.name);
      final existing = byId[key];
      byId[key] = existing == null
          ? c
          : existing.copyWith(
              questions: [...existing.questions, ...c.questions],
            );
    }
    return byId.values.toList();
  }

  /// Normalized answer for duplicate checks. Answers made only of symbols
  /// (e.g. "@" or "#") keep their raw form so they stay distinguishable.
  static String _answerKey(String answer) {
    // "C#" and "C++" would otherwise both normalize to "c".
    final normalized = normalizeText(
      answer.replaceAll('#', ' sharp ').replaceAll('+', ' plus '),
    );
    return normalized.isEmpty ? answer.trim().toLowerCase() : normalized;
  }

  /// Trimmed text on one line: line breaks and repeated spaces from the
  /// pasted AI answer are collapsed so the texts don't wrap oddly.
  static String? _string(Object? value) {
    if (value is! String) return null;
    final trimmed = value.replaceAll(_whitespace, ' ').trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String _short(String text) =>
      text.length <= 40 ? text : '${text.substring(0, 40)}…';
}
