import 'package:quizzy/data/models/category.dart';
import 'package:quizzy/data/models/question.dart';
import 'package:quizzy/data/models/question_set.dart';

Question question(String id, {String? text}) => Question(
  id: id,
  text: text ?? 'Frage $id',
  answers: ['Richtig $id', 'Falsch A $id', 'Falsch B $id', 'Falsch C $id'],
);

Category category(String name, int count, {String prefix = ''}) => Category(
  id: name.toLowerCase(),
  name: name,
  icon: 'quiz',
  questions: [for (var i = 0; i < count; i++) question('$prefix$name-$i')],
);

QuestionSet questionSet(
  String id,
  List<Category> categories, {
  bool enabled = true,
}) => QuestionSet(
  id: id,
  name: id,
  createdAt: DateTime.utc(2026),
  enabled: enabled,
  categories: categories,
);
