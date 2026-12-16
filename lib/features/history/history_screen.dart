import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../data/models/match_record.dart';
import '../../data/providers.dart';

/// List of finished matches with simple totals (task 2.12).
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyProvider);
    final records = history.value ?? const <MatchRecord>[];
    return Scaffold(
      appBar: AppBar(
        title: const Text(S.titleHistory),
        actions: [
          if (records.isNotEmpty)
            IconButton(
              tooltip: S.historyClear,
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _confirmClear(context, ref),
            ),
        ],
      ),
      body: SafeArea(
        child: history.isLoading && !history.hasValue
            ? const Center(child: CircularProgressIndicator())
            : records.isEmpty
            ? const _Empty()
            : ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  _Totals(records: records),
                  const SizedBox(height: AppSpacing.lg),
                  for (final r in records) ...[
                    _RecordTile(record: r),
                    const SizedBox(height: AppSpacing.sm + 2),
                  ],
                ],
              ),
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(S.historyClearTitle),
        content: const Text(S.historyClearText),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(S.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(S.historyClear),
          ),
        ],
      ),
    );
    if (ok == true) await ref.read(historyProvider.notifier).clear();
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.history, size: 56, color: AppColors.textMuted),
            const SizedBox(height: AppSpacing.md),
            Text(
              S.historyEmpty,
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.records});

  final List<MatchRecord> records;

  @override
  Widget build(BuildContext context) {
    var right = 0;
    var all = 0;
    for (final r in records) {
      for (final p in r.results) {
        right += p.correct;
        all += p.correct + p.wrong;
      }
    }
    final rate = all == 0 ? 0 : (right * 100 / all).round();
    return Row(
      children: [
        Expanded(
          child: _TotalBox(value: '${records.length}', label: S.historyGames),
        ),
        const SizedBox(width: AppSpacing.md - 4),
        Expanded(
          child: _TotalBox(value: '$rate %', label: S.historyHitRate),
        ),
      ],
    );
  }
}

class _TotalBox extends StatelessWidget {
  const _TotalBox({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: textTheme.headlineMedium?.copyWith(color: AppColors.gold),
          ),
          Text(label, style: textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({required this.record});

  final MatchRecord record;

  static String _two(int v) => v.toString().padLeft(2, '0');

  /// Player count and rule, e.g. „Solo · Blitzrunde“.
  static String _modeLabel(MatchRecord record) {
    final players = switch (record.mode) {
      MatchRecord.modeSolo => S.modeSoloShort,
      MatchRecord.modeDuel => S.modeDuel,
      MatchRecord.modeParty => S.modeParty,
      _ => S.modeLocalShort,
    };
    final rule = switch (record.rule) {
      'blitz' => S.modeBlitz,
      'survival' => S.modeSurvival,
      _ => S.ruleClassic,
    };
    return '$players · $rule';
  }

  static String formatDate(DateTime d) =>
      '${_two(d.day)}.${_two(d.month)}.${d.year}, '
      '${_two(d.hour)}:${_two(d.minute)}';

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final winner = record.winnerName;
    final score = record.results.map((p) => p.points).join(' : ');
    final names = record.results.map((p) => p.name).join(' vs. ');
    final solo = record.mode == MatchRecord.modeSolo;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card - 4),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(names, style: textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  [
                    formatDate(record.playedAt.toLocal()),
                    _modeLabel(record),
                    if (record.categoryName != null) record.categoryName!,
                  ].join(' · '),
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                if (solo)
                  Text(
                    S.soloCorrectWrong(
                      record.results.first.correct,
                      record.results.first.wrong,
                    ),
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.textMuted,
                    ),
                  )
                else
                  Text(
                    winner == null ? S.historyDraw : S.historyWin(winner),
                    style: textTheme.labelMedium?.copyWith(
                      color: winner == null
                          ? AppColors.textMuted
                          : AppColors.gold,
                    ),
                  ),
              ],
            ),
          ),
          Text(score, style: textTheme.titleLarge),
        ],
      ),
    );
  }
}
