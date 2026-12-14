import 'dart:convert';

import '../../core/strings.dart';
import '../../core/utils/id.dart';
import 'set_validator.dart';

/// Turns pasted text (often an AI chat answer) into a validated set.
/// Removes code fences and any text before the first `{` and after the
/// last `}` (plan section 8).
class SetImporter {
  const SetImporter({this.validator = const SetValidator()});

  final SetValidator validator;

  ValidationResult parse(
    String raw, {
    String? id,
    DateTime? createdAt,
    bool isDefault = false,
  }) {
    final cleaned = extractJson(raw);
    if (cleaned == null) {
      return const ValidationResult(errors: [S.importErrorJson], warnings: []);
    }
    Object? decoded;
    try {
      decoded = jsonDecode(cleaned);
    } on FormatException {
      return const ValidationResult(errors: [S.importErrorJson], warnings: []);
    }
    return validator.validate(
      decoded,
      id: id ?? newId(),
      createdAt: createdAt ?? DateTime.now(),
      isDefault: isDefault,
    );
  }

  /// Returns the JSON object text inside [raw], or `null` if there is none.
  static String? extractJson(String raw) {
    final start = raw.indexOf('{');
    final end = raw.lastIndexOf('}');
    if (start < 0 || end <= start) return null;
    return raw.substring(start, end + 1);
  }
}
