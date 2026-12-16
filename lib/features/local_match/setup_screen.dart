import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../core/utils/id.dart';
import '../../core/widgets/player_dot.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/models/player.dart';
import '../../data/models/question_set.dart';
import '../../data/providers.dart';
import '../../domain/match/match_config.dart';
import '../../domain/pool/question_pool.dart';
import 'local_match_controller.dart';

/// Player names and set selection for a local match (task 2.6).
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key, this.betting = false});

  /// Wetteinsatz rule (plan section 10).
  final bool betting;

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  final _names = [TextEditingController(), TextEditingController()];
  Set<String>? _selected;
  bool _prefilled = false;

  @override
  void initState() {
    super.initState();
    for (final c in _names) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in _names) {
      c.dispose();
    }
    super.dispose();
  }

  void _prefill(List<String> names) {
    if (_prefilled) return;
    _prefilled = true;
    for (var i = 0; i < 2 && i < names.length; i++) {
      if (_names[i].text.isEmpty) _names[i].text = names[i];
    }
  }

  List<String> get _trimmed => [for (final c in _names) c.text.trim()];

  Future<void> _start(List<QuestionSet> chosen) async {
    final names = _trimmed;
    final settings = ref.read(settingsProvider).value;
    final memory = await ref.read(playMemoryProvider.future);
    await ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(lastPlayerNames: names));
    ref
        .read(localMatchControllerProvider.notifier)
        .start(
          players: [for (final n in names) Player(id: newId(), name: n)],
          pool: QuestionPool.fromSets(chosen, includeEstimates: true),
          memory: memory,
          config: MatchConfig(
            timeLimitSeconds: settings == null ? 20 : settings.timeLimitSeconds,
            betting: widget.betting,
          ),
        );
    if (mounted) context.go('/play/local/game');
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    settings.whenData((s) => _prefill(s.lastPlayerNames));
    final setsAsync = ref.watch(setsProvider);
    final sets = setsAsync.value ?? const <QuestionSet>[];
    final active = sets.where((s) => s.enabled).toList();
    if (setsAsync.hasValue) _selected ??= {for (final s in active) s.id};
    final selected = _selected ?? <String>{};
    final chosen = active.where((s) => selected.contains(s.id)).toList();
    final pool = QuestionPool.fromSets(chosen, includeEstimates: true);
    final playable = pool
        .playableCategories(const MatchConfig().minQuestionsPerCategory)
        .length;
    final names = _trimmed;
    final namesOk =
        names.every((n) => n.isNotEmpty) &&
        names[0].toLowerCase() != names[1].toLowerCase();
    final canStart = namesOk && chosen.isNotEmpty && playable > 0;

    String? hint;
    if (chosen.isEmpty) {
      hint = S.setupNoSets;
    } else if (playable == 0) {
      hint = S.setupNoCategories;
    } else if (playable < 4) {
      hint = S.setupFewCategories(playable);
    } else if (names.every((n) => n.isNotEmpty) && !namesOk) {
      hint = S.setupSameNames;
    }

    return Scaffold(
      appBar: AppBar(title: const Text(S.titleLocalSetup)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            for (var i = 0; i < 2; i++) ...[
              Text(
                i == 0 ? S.setupPlayer1 : S.setupPlayer2,
                style: textTheme.labelMedium?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: AppSpacing.xs + 2),
              TextField(
                key: ValueKey('player-name-$i'),
                controller: _names[i],
                textCapitalization: TextCapitalization.words,
                maxLength: 20,
                decoration: InputDecoration(
                  hintText: S.setupNameHint,
                  counterText: '',
                  prefixIcon: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md + 3),
                    child: CircleAvatar(
                      radius: 5,
                      backgroundColor: playerColor(i),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: Text(S.setupSets, style: textTheme.titleMedium),
                ),
                Text(
                  S.setupQuestionCount(pool.questionCount),
                  style: textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final set in active)
                  FilterChip(
                    label: Text('${set.name} · ${set.questionCount}'),
                    selected: selected.contains(set.id),
                    showCheckmark: false,
                    selectedColor: AppColors.gold,
                    labelStyle: TextStyle(
                      color: selected.contains(set.id)
                          ? AppColors.background
                          : AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    side: BorderSide(
                      color: selected.contains(set.id)
                          ? AppColors.gold
                          : AppColors.outline,
                    ),
                    onSelected: (on) => setState(() {
                      on ? selected.add(set.id) : selected.remove(set.id);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(S.setupDuplicatesHint, style: textTheme.bodySmall),
            if (hint != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                hint,
                style: textTheme.bodyMedium?.copyWith(color: AppColors.gold),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: PrimaryButton(
            label: S.setupStart,
            onPressed: canStart ? () => _start(chosen) : null,
          ),
        ),
      ),
    );
  }
}
