import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/primary_button.dart';
import 'solo_controller.dart';

/// Between two runs on one device: the phone goes to the next player.
class SoloHandoverScreen extends ConsumerWidget {
  const SoloHandoverScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(soloControllerProvider);
    if (session == null || !session.needsHandover) {
      return Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => context.go('/'),
            child: const Text(S.backToHome),
          ),
        ),
      );
    }
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text(S.titleLocalHandover),
        automaticallyImplyLeading: false,
      ),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              S.soloHandoverTitle(session.nextName),
              style: textTheme.displaySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              S.soloHandoverText,
              style: textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(
              label: S.soloStart,
              onPressed: () {
                ref.read(soloControllerProvider.notifier).startNextRun();
                context.go('/play/solo/game');
              },
            ),
          ],
        ),
      ),
    );
  }
}
