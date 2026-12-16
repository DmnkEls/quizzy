import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../domain/solo/solo_engine.dart';

/// Step 1: how many players, Step 2 (`/play/rules`): which rule.
class ModeSelectScreen extends StatelessWidget {
  const ModeSelectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(S.playersTitle)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          _ModeCard(
            title: S.playersSolo,
            subtitle: S.playersSoloSub,
            onTap: () => context.push('/play/rules?players=solo'),
          ),
          const SizedBox(height: AppSpacing.md),
          _ModeCard(
            title: S.playersLocal,
            subtitle: S.playersLocalSub,
            onTap: () => context.push('/play/rules?players=local'),
          ),
          const SizedBox(height: AppSpacing.md),
          _ModeCard(
            title: S.playersDuel,
            subtitle: S.playersDuelSub,
            onTap: () => context.push('/play/rules?players=duel'),
          ),
          const SizedBox(height: AppSpacing.md),
          _ModeCard(
            title: S.playersParty,
            subtitle: S.playersPartySub,
            onTap: () => context.push('/play/rules?players=party'),
          ),
        ],
      ),
    );
  }
}

/// Step 2: the rule for the chosen player count. Rules a count does not
/// support yet show „Bald verfügbar“.
class RuleSelectScreen extends StatelessWidget {
  const RuleSelectScreen({super.key, required this.players});

  /// `solo`, `local`, `duel` or `party`.
  final String players;

  bool get _networked => players == 'duel' || players == 'party';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(S.ruleTitle)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          _ModeCard(
            title: S.ruleClassic,
            subtitle: S.ruleClassicSub,
            onTap: () => context.push(_classicRoute),
          ),
          const SizedBox(height: AppSpacing.md),
          if (players != 'solo') ...[
            const SizedBox(height: AppSpacing.md),
            _ModeCard(
              title: S.ruleBet,
              subtitle: S.ruleBetSub,
              enabled: players == 'local',
              onTap: () => context.push('/play/local/setup?bet=1'),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          if (players == 'party') ...[
            _ModeCard(
              title: S.ruleTournament,
              subtitle: S.ruleTournamentSub,
              onTap: () => context.push('/play/net?mode=party&rule=tournament'),
            ),
            const SizedBox(height: AppSpacing.md),
            _ModeCard(
              title: S.ruleTeam,
              subtitle: S.ruleTeamSub,
              onTap: () => context.push('/play/net?mode=party&rule=team'),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          _ModeCard(
            title: S.modeBlitz,
            subtitle: S.ruleBlitzSub,
            enabled: !_networked,
            onTap: () => context.push(_soloRoute(RunRule.blitz)),
          ),
          const SizedBox(height: AppSpacing.md),
          _ModeCard(
            title: S.modeSurvival,
            subtitle: S.ruleSurvivalSub,
            enabled: !_networked,
            onTap: () => context.push(_soloRoute(RunRule.survival)),
          ),
        ],
      ),
    );
  }

  String get _classicRoute => switch (players) {
    'local' => '/play/local/setup',
    'duel' => '/play/net?mode=duel',
    'party' => '/play/net?mode=party',
    _ => _soloRoute(RunRule.classic),
  };

  String _soloRoute(RunRule rule) =>
      '/play/solo?rule=${rule.name}&players=${players == 'local' ? 2 : 1}';
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.subtitle,
    this.enabled = true,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = enabled ? AppColors.textMuted : AppColors.textMuted;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: textTheme.titleLarge?.copyWith(
                        color: enabled ? AppColors.textPrimary : muted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(subtitle, style: textTheme.bodySmall),
                  ],
                ),
              ),
              if (!enabled)
                Text(
                  S.comingSoon,
                  style: textTheme.bodySmall?.copyWith(color: muted),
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
