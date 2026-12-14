import 'dart:convert';

import '../models/question_set.dart';

/// Writes a set in the import format (plan section 8), so it can be shared
/// and imported again on another device (task 3.6).
String exportSetJson(QuestionSet set) {
  final data = {
    'format': 'quizzy-set',
    'version': 1,
    'name': set.name,
    if (set.description != null) 'description': set.description,
    'language': 'de',
    'categories': [
      for (final c in set.categories)
        {
          'name': c.name,
          'icon': c.icon,
          'questions': [
            for (final q in c.questions)
              {
                'question': q.text,
                // The first answer is always the correct one.
                'correct': q.answers.first,
                'wrong': q.answers.skip(1).toList(),
                if (q.explanation != null) 'explanation': q.explanation,
                'difficulty': q.difficulty,
              },
          ],
        },
    ],
  };
  return const JsonEncoder.withIndent('  ').convert(data);
}
