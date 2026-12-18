import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../data/models/question_set.dart';
import '../../data/providers.dart';

/// All sets with an on/off switch (task 3.4).
class SetsScreen extends ConsumerWidget {
  const SetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sets = ref.watch(setsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(S.titleSets)),
      body: SafeArea(
        child: sets.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => const Center(child: Text(S.importErrorFormat)),
          data: (list) => ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              for (final set in list) ...[
                _SetTile(
                  set: set,
                  enabledCount: list.where((s) => s.enabled).length,
                ),
                const SizedBox(height: AppSpacing.sm + 2),
              ],
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: () => context.push('/sets/import'),
                icon: const Icon(Icons.content_paste),
                label: const Text(S.titleSetImport),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: () => context.push('/sets/prompt'),
                icon: const Icon(Icons.auto_awesome),
                label: const Text(S.setsCreateWithAi),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SetTile extends ConsumerWidget {
  const _SetTile({required this.set, required this.enabledCount});

  final QuestionSet set;
  final int enabledCount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    // The last active set cannot be switched off.
    final lastActive = set.enabled && enabledCount == 1;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.card - 4),
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.xs,
          AppSpacing.xs,
        ),
        onTap: () => context.push('/sets/${set.id}'),
        leading: set.isDefault
            ? const Icon(Icons.lock_outline, color: AppColors.textMuted)
            : null,
        title: Text(set.name, style: textTheme.titleMedium),
        subtitle: Text(
          set.isDefault
              ? S.setsLocked
              : '${S.setsQuestionsCategories(set.questionCount, set.categories.length)}\n'
                    '${S.setsKindCounts(set.quizCount, set.estimateCount)}',
          style: textTheme.bodySmall,
        ),
        trailing: Switch(
          key: ValueKey('set-switch-${set.id}'),
          value: set.enabled,
          activeThumbColor: AppColors.gold,
          onChanged: lastActive
              ? (_) => ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text(S.setsKeepOne)))
              : (v) => ref.read(setsProvider.notifier).setEnabled(set.id, v),
        ),
      ),
    );
  }
}
