import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';

/// Startseite: Logo und die drei Hauptbereiche.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: S.homeSettingsTooltip,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpacing.xl),
              const AppLogo(),
              const SizedBox(height: AppSpacing.sm),
              Text(
                S.appTagline,
                textAlign: TextAlign.center,
                style: textTheme.bodyLarge?.copyWith(
                  color: textTheme.bodySmall?.color,
                ),
              ),
              const Spacer(),
              PrimaryButton(
                label: S.homePlay,
                icon: Icons.play_arrow,
                onPressed: () => context.push('/play'),
              ),
              const SizedBox(height: AppSpacing.md - 4),
              SecondaryButton(
                label: S.homeSets,
                icon: Icons.layers_outlined,
                onPressed: () => context.push('/sets'),
              ),
              const SizedBox(height: AppSpacing.md - 4),
              SecondaryButton(
                label: S.homeHistory,
                icon: Icons.history,
                onPressed: () => context.push('/history'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
