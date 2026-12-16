import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/strings.dart';
import '../../core/theme/spacing.dart';

/// Platzhalter für Screens, die in späteren Schritten gebaut werden.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({
    super.key,
    required this.title,
    this.showBackToHome = false,
  });

  final String title;
  final bool showBackToHome;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                S.placeholderText,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              if (showBackToHome) ...[
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: () => context.go('/'),
                  child: const Text(S.backToHome),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
