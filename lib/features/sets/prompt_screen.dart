import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../core/utils/text_normalize.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/models/question_set.dart';
import '../../data/providers.dart';
import 'prompt_text.dart';

/// Form that fills the KI prompt and copies it (task 3.1).
class PromptScreen extends ConsumerStatefulWidget {
  const PromptScreen({super.key});

  @override
  ConsumerState<PromptScreen> createState() => _PromptScreenState();
}

class _PromptScreenState extends ConsumerState<PromptScreen> {
  final _topic = TextEditingController();
  final _newCategory = TextEditingController();
  // Chosen category names, each shown once (compared by categoryKey).
  final List<String> _chosen = [];
  double _questions = 12;
  // Schätzfragen per category; 0 keeps the plain version 1 format.
  double _estimates = 0;
  String _difficulty = S.promptMixed;

  @override
  void dispose() {
    _topic.dispose();
    _newCategory.dispose();
    super.dispose();
  }

  /// Every category name already in use, one entry per [categoryKey].
  List<String> _existingCategories(List<QuestionSet> sets) {
    final byKey = <String, String>{};
    for (final set in sets) {
      for (final c in set.categories) {
        byKey.putIfAbsent(categoryKey(c.name), () => c.name);
      }
    }
    return byKey.values.toList()..sort();
  }

  bool _isChosen(String name) =>
      _chosen.any((c) => categoryKey(c) == categoryKey(name));

  void _toggle(String name) {
    setState(() {
      if (_isChosen(name)) {
        _chosen.removeWhere((c) => categoryKey(c) == categoryKey(name));
      } else if (_chosen.length < 8) {
        _chosen.add(name);
      }
    });
  }

  void _addNew() {
    final name = _newCategory.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) return;
    if (!_isChosen(name) && _chosen.length < 8) {
      setState(() => _chosen.add(name));
    }
    _newCategory.clear();
  }

  Future<void> _copy() async {
    final messenger = ScaffoldMessenger.of(context);
    if (_topic.text.trim().isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text(S.promptTopicMissing)),
      );
      return;
    }
    _addNew();
    final text = buildSetPrompt(
      topic: _topic.text,
      categories: _chosen,
      questionsPerCategory: _questions.round(),
      difficulty: _difficulty,
      estimatesPerCategory: _estimates.round(),
    );
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(const SnackBar(content: Text(S.promptCopied)));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final existing = _existingCategories(
      ref.watch(setsProvider).value ?? const <QuestionSet>[],
    );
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
            Text(S.promptCategoriesPick, style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final name in {...existing, ..._chosen}.toList()..sort())
                  FilterChip(
                    label: Text(name),
                    selected: _isChosen(name),
                    selectedColor: AppColors.gold,
                    onSelected: (_) => _toggle(name),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newCategory,
                    maxLength: 30,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: S.promptNewCategory,
                      hintText: S.promptNewCategoryHint,
                    ),
                    onSubmitted: (_) => setState(_addNew),
                  ),
                ),
                IconButton(
                  tooltip: S.promptAddCategory,
                  icon: const Icon(Icons.add_circle, color: AppColors.gold),
                  onPressed: () => setState(_addNew),
                ),
              ],
            ),
            Text(S.promptCategoriesHint, style: textTheme.bodySmall),
            const SizedBox(height: AppSpacing.md),
            Text(
              S.promptQuestions(_questions.round()),
              style: textTheme.titleSmall,
            ),
            Slider(
              value: _questions,
              min: 5,
              max: 50,
              divisions: 45,
              activeColor: AppColors.gold,
              onChanged: (v) => setState(() => _questions = v),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              S.promptEstimates(_estimates.round()),
              style: textTheme.titleSmall,
            ),
            Text(S.promptEstimatesHint, style: textTheme.bodySmall),
            Slider(
              value: _estimates,
              max: 10,
              divisions: 10,
              activeColor: AppColors.gold,
              onChanged: (v) => setState(() => _estimates = v),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(S.promptDifficulty, style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            SegmentedButton<String>(
              // No check icon: it squeezed "gemischt" into two lines.
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: S.promptEasy,
                  label: _SegmentLabel(S.promptEasy),
                ),
                ButtonSegment(
                  value: S.promptMixed,
                  label: _SegmentLabel(S.promptMixed),
                ),
                ButtonSegment(
                  value: S.promptHard,
                  label: _SegmentLabel(S.promptHard),
                ),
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

/// One line only, so a short word is never broken in the middle.
class _SegmentLabel extends StatelessWidget {
  const _SegmentLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, maxLines: 1, softWrap: false, overflow: TextOverflow.fade);
}
