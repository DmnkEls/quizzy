import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/player_dot.dart';
import '../../domain/match/match_state.dart';
import 'local_match_controller.dart';

/// Full-screen "hand the phone over" view; nothing of the previous player
/// is visible (task 2.8).
class HandoverView extends ConsumerWidget {
  const HandoverView({super.key, required this.match});

  final MatchState match;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final next = match.current.name;
    final previous = match.opponentPlayer.name;
    final color = playerColor(match.currentPlayer);
    void confirm() =>
        ref.read(localMatchControllerProvider.notifier).confirmHandover();

    return Semantics(
      button: true,
      label: S.handoverConfirm(next),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: confirm,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              children: [
                const Spacer(),
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.phonelink_ring_outlined,
                    size: 56,
                    color: color,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  S.handoverDone(previous),
                  style: textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  S.handoverTitle(next),
                  style: textTheme.displaySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  S.handoverHint(previous),
                  style: textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
                const Spacer(),
                OutlinedButton(
                  onPressed: confirm,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: color,
                    side: BorderSide(color: color),
                  ),
                  child: Text(S.handoverConfirm(next)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
