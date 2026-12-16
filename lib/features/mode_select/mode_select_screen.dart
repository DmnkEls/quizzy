import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';

/// Modusauswahl. Einzelspieler zeigt „Bald verfügbar“, die übrigen Modi sind aktiv.
class ModeSelectScreen extends StatelessWidget {
  const ModeSelectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(S.modeTitle)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          _ModeCard(
            title: S.modeLocal,
            enabled: true,
            onTap: () => context.push('/play/local/setup'),
          ),
          const SizedBox(height: AppSpacing.md),
          const _ModeCard(title: S.modeSingle, enabled: false),
          const SizedBox(height: AppSpacing.md),
          _ModeCard(
            title: S.modeDuel,
            enabled: true,
            onTap: () => context.push('/play/net?mode=duel'),
          ),
          const SizedBox(height: AppSpacing.md),
          _ModeCard(
            title: S.modeParty,
            enabled: true,
            onTap: () => context.push('/play/net?mode=party'),
          ),
        ],
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({required this.title, required this.enabled, this.onTap});

  final String title;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: textTheme.titleLarge?.copyWith(
                    color: enabled
                        ? AppColors.textPrimary
                        : AppColors.textMuted,
                  ),
                ),
              ),
              if (!enabled)
                Text(
                  S.comingSoon,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                  ),
                )
              else
                const Icon(Icons.chevron_right, color: AppColors.gold),
            ],
          ),
        ),
      ),
    );
  }
}
