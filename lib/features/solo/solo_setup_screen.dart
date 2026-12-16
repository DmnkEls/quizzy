import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/category_icon.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/models/match_record.dart';
import '../../data/models/question_set.dart';
import '../../data/providers.dart';
import '../../domain/pool/question_pool.dart';
import '../../domain/solo/solo_engine.dart';
import 'solo_controller.dart';

/// Setup of a solo or hot-seat run. The classic rule lets a solo player pick
/// a category. Blitz and Survival start at once; with two players on one
/// device, the names are asked first.
class SoloSetupScreen extends ConsumerStatefulWidget {
  const SoloSetupScreen({super.key, required this.rule, required this.players});

  final RunRule rule;

  /// 1 for solo, 2 for two players on one device.
  final int players;

  @override
  ConsumerState<SoloSetupScreen> createState() => _SoloSetupScreenState();
}

class _SoloSetupScreenState extends ConsumerState<SoloSetupScreen> {
  final _names = [TextEditingController(), TextEditingController()];
  bool _prefilled = false;

  @override
  void dispose() {
    for (final c in _names) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> get _trimmed => [
    for (var i = 0; i < widget.players; i++) _names[i].text.trim(),
  ];

  bool get _namesOk {
    final names = _trimmed;
    if (names.any((n) => n.isEmpty)) return false;
    return widget.players == 1 ||
        names[0].toLowerCase() != names[1].toLowerCase();
  }

  void _prefill(List<String> last) {
    if (_prefilled) return;
    _prefilled = true;
    for (var i = 0; i < 2 && i < last.length; i++) {
      _names[i].text = last[i];
    }
    if (_names[0].text.isEmpty) _names[0].text = S.soloDefaultName(1);
    if (_names[1].text.isEmpty) _names[1].text = S.soloDefaultName(2);
  }

  @override
  Widget build(BuildContext context) {
    final sets = ref.watch(setsProvider).value ?? const <QuestionSet>[];
    final pool = QuestionPool.fromSets(
      sets.where((s) => s.enabled).toList(),
      includeEstimates: true,
    );
    final history = ref.watch(historyProvider).value ?? const <MatchRecord>[];
    final settings = ref.watch(settingsProvider);
    settings.whenData((s) => _prefill(s.lastPlayerNames));
    final textTheme = Theme.of(context).textTheme;
    final classic = widget.rule == RunRule.classic;

    return Scaffold(
      appBar: AppBar(title: Text(ruleTitle(widget.rule))),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          if (widget.players == 2) ...[
            Text(S.soloHotSeatIntro, style: textTheme.bodyLarge),
            const SizedBox(height: AppSpacing.md),
            for (var i = 0; i < 2; i++) ...[
              TextField(
                controller: _names[i],
                maxLength: 20,
                decoration: InputDecoration(
                  labelText: S.soloDefaultName(i + 1),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            const SizedBox(height: AppSpacing.md),
          ],
          if (classic && widget.players == 1)
            ..._categoryList(context, pool, history)
          else ...[
            Text(ruleIntro(widget.rule), style: textTheme.bodyLarge),
            const SizedBox(height: AppSpacing.md),
            _BestLine(best: bestSoloScore(history, widget.rule)),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: S.soloStart,
              icon: widget.rule == RunRule.blitz ? Icons.bolt : Icons.favorite,
              onPressed: pool.questionCount > 0 && _namesOk
                  ? () => _start(pool)
                  : null,
            ),
            if (pool.questionCount == 0) ...[
              const SizedBox(height: AppSpacing.md),
              Text(S.soloNoQuestions, style: textTheme.bodySmall),
            ],
          ],
        ],
      ),
    );
  }

  List<Widget> _categoryList(
    BuildContext context,
    QuestionPool pool,
    List<MatchRecord> history,
  ) {
    final playable = pool.playableCategories(SoloRules.minQuestions);
    final textTheme = Theme.of(context).textTheme;
    if (playable.isEmpty) {
      return [Text(S.soloNoCategory, style: textTheme.bodyLarge)];
    }
    return [
      Text(S.soloSingleIntro, style: textTheme.bodyLarge),
      const SizedBox(height: AppSpacing.lg),
      for (final c in playable) ...[
        AppCard(
          onTap: () => _start(pool, category: c),
          child: Row(
            children: [
              Icon(categoryIcon(c.icon), color: AppColors.gold),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.name, style: textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      S.soloCategoryCount(c.questions.length),
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              _BestLine(
                best: bestSoloScore(history, widget.rule, categoryName: c.name),
                compact: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm + 2),
      ],
    ];
  }

  Future<void> _start(QuestionPool pool, {PoolCategory? category}) async {
    final memory = await ref.read(playMemoryProvider.future);
    final names = _trimmed;
    if (widget.players == 2) {
      await ref
          .read(settingsProvider.notifier)
          .change((s) => s.copyWith(lastPlayerNames: names));
    }
    ref
        .read(soloControllerProvider.notifier)
        .start(
          rule: widget.rule,
          names: names,
          pool: pool,
          category: category,
          memory: memory,
        );
    if (mounted) context.go('/play/solo/game');
  }
}

/// Title of a rule, shared by the screens.
String ruleTitle(RunRule rule) => switch (rule) {
  RunRule.classic => S.ruleClassic,
  RunRule.blitz => S.modeBlitz,
  RunRule.survival => S.modeSurvival,
};

String ruleIntro(RunRule rule) => switch (rule) {
  RunRule.classic => S.soloSingleIntro,
  RunRule.blitz => S.soloBlitzIntro,
  RunRule.survival => S.soloSurvivalIntro,
};

class _BestLine extends StatelessWidget {
  const _BestLine({required this.best, this.compact = false});

  final int? best;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium
        ?.copyWith(color: best == null ? AppColors.textMuted : AppColors.gold);
    final text = best == null
        ? S.soloBestNone
        : compact
        ? '${best!}'
        : S.soloBest(best!);
    return Text(text, style: style, textAlign: TextAlign.end);
  }
}
