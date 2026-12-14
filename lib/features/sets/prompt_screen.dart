import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/primary_button.dart';
import 'prompt_text.dart';

/// Form that fills the KI prompt and copies it (task 3.1).
class PromptScreen extends StatefulWidget {
  const PromptScreen({super.key});

  @override
  State<PromptScreen> createState() => _PromptScreenState();
}

class _PromptScreenState extends State<PromptScreen> {
  final _topic = TextEditingController();
  double _categories = 4;
  double _questions = 12;
  String _difficulty = S.promptMixed;

  @override
  void dispose() {
    _topic.dispose();
    super.dispose();
  }

  Future<void> _copy() async {
    final messenger = ScaffoldMessenger.of(context);
    if (_topic.text.trim().isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text(S.promptTopicMissing)),
      );
      return;
    }
    final text = buildSetPrompt(
      topic: _topic.text,
      categories: _categories.round(),
      questionsPerCategory: _questions.round(),
      difficulty: _difficulty,
    );
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(const SnackBar(content: Text(S.promptCopied)));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text(S.setsCreateWithAi)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Text(S.promptIntro, style: textTheme.bodySmall),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _topic,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: S.promptTopic,
                hintText: S.promptTopicHint,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              S.promptCategories(_categories.round()),
              style: textTheme.titleSmall,
            ),
            Slider(
              value: _categories,
              min: 1,
              max: 8,
              divisions: 7,
              activeColor: AppColors.gold,
              onChanged: (v) => setState(() => _categories = v),
            ),
            Text(
              S.promptQuestions(_questions.round()),
              style: textTheme.titleSmall,
            ),
            Slider(
              value: _questions,
              min: 5,
              max: 30,
              divisions: 25,
              activeColor: AppColors.gold,
              onChanged: (v) => setState(() => _questions = v),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(S.promptDifficulty, style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: S.promptEasy, label: Text(S.promptEasy)),
                ButtonSegment(value: S.promptMixed, label: Text(S.promptMixed)),
                ButtonSegment(value: S.promptHard, label: Text(S.promptHard)),
              ],
              selected: {_difficulty},
              onSelectionChanged: (s) => setState(() => _difficulty = s.first),
            ),
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(label: S.promptCopy, onPressed: _copy),
            const SizedBox(height: AppSpacing.lg),
            Text(S.promptSteps, style: textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
