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
    final repaired = repairPastedJson(cleaned);
    Object? decoded;
    try {
      decoded = jsonDecode(repaired);
    } on FormatException catch (e) {
      final at = locateError(repaired, e.offset);
      return ValidationResult(
        errors: [S.importErrorJsonAt(at.line, at.column, at.snippet)],
        warnings: const [],
      );
    }
    return validator.validate(
      decoded,
      id: id ?? newId(),
      createdAt: createdAt ?? DateTime.now(),
      isDefault: isDefault,
    );
  }

  /// Undoes formatting that chat windows add when text is copied: Markdown
  /// escapes such as `\[` and HTML entities such as `&amp;` or `&#34;`.
  /// Only sequences that are never valid JSON are touched, so correct JSON
  /// keeps its meaning.
  static String repairPastedJson(String text) {
    var s = text
        .replaceAll('\u00A0', ' ')
        .replaceAll(RegExp('[\u200B\uFEFF]'), '');
    s = s.replaceAllMapped(
      RegExp(r'\\([\[\]()*_~`#\-.!<>+=|{}])'),
      (m) => m[1]!,
    );
    // Copied text can be escaped twice (`&amp;#34;`), so decode until stable.
    for (var pass = 0; pass < 3; pass++) {
      final decoded = s.replaceAllMapped(
        RegExp(r'&(#x[0-9a-fA-F]+|#[0-9]+|quot|apos|lt|gt|amp);'),
        (m) => _entityText(m[1]!),
      );
      if (decoded == s) break;
      s = decoded;
    }
    return s;
  }

  static String _entityText(String entity) {
    const named = {'quot': 34, 'apos': 39, 'lt': 60, 'gt': 62, 'amp': 38};
    final int? code;
    if (named.containsKey(entity)) {
      code = named[entity];
    } else if (entity.startsWith('#x')) {
      code = int.tryParse(entity.substring(2), radix: 16);
    } else {
      code = int.tryParse(entity.substring(1));
    }
    // Numbers outside Unicode are left as they are instead of crashing.
    if (code == null || code > 0x10FFFF) return '&$entity;';
    if (code == 34) return r'\"';
    if (code == 92) return r'\\';
    return String.fromCharCode(code);
  }

  /// Line and column (1-based) of [offset] in [text], plus a short excerpt
  /// around it for the error message.
  static ({int line, int column, String snippet}) locateError(
    String text,
    int? offset,
  ) {
    final at = (offset ?? 0).clamp(0, text.length);
    final before = text.substring(0, at);
    final line = '\n'.allMatches(before).length + 1;
    final column = at - (before.lastIndexOf('\n') + 1) + 1;
    final from = (at - 25).clamp(0, text.length);
    final to = (at + 25).clamp(0, text.length);
    final snippet = text.substring(from, to).replaceAll('\n', ' ').trim();
    return (line: line, column: column, snippet: snippet);
  }

  /// Returns the JSON object text inside [raw], or `null` if there is none.
  static String? extractJson(String raw) {
    final start = raw.indexOf('{');
    final end = raw.lastIndexOf('}');
    if (start < 0 || end <= start) return null;
    return raw.substring(start, end + 1);
  }
}
