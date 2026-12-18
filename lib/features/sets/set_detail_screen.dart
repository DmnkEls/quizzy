import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/navigation.dart';
import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../data/export/set_exporter.dart';
import '../../data/models/question_set.dart';
import '../../data/providers.dart';

/// Categories, rename, export and delete of one set (tasks 3.3, 3.4, 3.6).
class SetDetailScreen extends ConsumerWidget {
  const SetDetailScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sets = ref.watch(setsProvider).value ?? const <QuestionSet>[];
    QuestionSet? set;
    for (final s in sets) {
      if (s.id == id) set = s;
    }
    if (set == null) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: S.setsBack,
            icon: const Icon(Icons.arrow_back),
            onPressed: () => backToSets(context),
          ),
          title: const Text(S.titleSetDetail),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final current = set;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: S.setsBack,
          icon: const Icon(Icons.arrow_back),
          onPressed: () => backToSets(context),
        ),
        title: Text(current.name),
        actions: [
          if (!current.isDefault)
            IconButton(
              tooltip: S.setsRename,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _rename(context, ref, current),
            ),
          if (!current.isDefault)
            IconButton(
              tooltip: S.setsDelete,
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _delete(context, ref, current),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Text(
              S.setsQuestionsCategories(
                current.questionCount,
                current.categories.length,
              ),
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                const Icon(
                  Icons.quiz_outlined,
                  size: 18,
                  color: AppColors.gold,
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  S.setsKindCounts(current.quizCount, current.estimateCount),
                  style: textTheme.bodySmall,
                ),
              ],
            ),
            if (current.isDefault)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(S.setsLocked, style: textTheme.bodySmall),
              ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: exportSetJson(current)),
                );
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text(S.setsCopied)));
              },
              icon: const Icon(Icons.copy),
              label: const Text(S.setsCopyJson),
            ),
            const SizedBox(height: AppSpacing.lg),
            for (final c in current.categories)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(c.name),
                subtitle: Text(
                  S.setsKindCounts(
                    c.questions.where((q) => !q.isEstimate).length,
                    c.questions.where((q) => q.isEstimate).length,
                  ),
                  style: textTheme.bodySmall,
                ),
                children: [
                  for (final q in c.questions)
                    ListTile(
                      dense: true,
                      leading: Icon(
                        q.isEstimate ? Icons.straighten : Icons.quiz_outlined,
                        color: q.isEstimate
                            ? AppColors.gold
                            : AppColors.textMuted,
                      ),
                      title: Text(q.text),
                      subtitle: Text(
                        '${q.isEstimate ? S.estimateAnswerLabel(q.answers.first, q.unit!) : q.answers.first} · '
                        '${S.difficultyLabel(q.difficulty)}',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.turquoise,
                        ),
                      ),
                      trailing: _KindBadge(isEstimate: q.isEstimate),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    QuestionSet set,
  ) async {
    final controller = TextEditingController(text: set.name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(S.setsRename),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(labelText: S.setsRenameHint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(S.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text(S.setsSave),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty || name == set.name) return;
    await ref.read(setsProvider.notifier).save(set.copyWith(name: name));
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    QuestionSet set,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(S.setsDeleteTitle(set.name)),
        content: const Text(S.setsDeleteText),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(S.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(S.setsDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(setsProvider.notifier).delete(set.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text(S.setsDeleted)));
    backToSets(context);
  }
}

/// Visible label that tells a Schätzfrage apart from a classic question.
class _KindBadge extends StatelessWidget {
  const _KindBadge({required this.isEstimate});

  final bool isEstimate;

  @override
  Widget build(BuildContext context) {
    final color = isEstimate ? AppColors.gold : AppColors.textMuted;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs + 2,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(AppRadius.small),
        border: Border.all(color: color),
      ),
      child: Text(
        isEstimate ? S.estimateBadge : S.quizBadge,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
      ),
    );
  }
}
