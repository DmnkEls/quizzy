import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/joker_badge.dart';
import '../../core/widgets/player_dot.dart';
import '../../core/widgets/primary_button.dart';
import '../../domain/match/match_state.dart';
import 'local_match_controller.dart';

/// The current player picks the Gegnerfrage for the opponent (task 2.7).
class JokerView extends ConsumerStatefulWidget {
  const JokerView({super.key, required this.match});

  final MatchState match;

  @override
  ConsumerState<JokerView> createState() => _JokerViewState();
}

class _JokerViewState extends ConsumerState<JokerView> {
  String? _picked;

  @override
  Widget build(BuildContext context) {
    final match = widget.match;
    final textTheme = Theme.of(context).textTheme;
    final options = match.jokerOptions[match.currentPlayer] ?? const [];
    final opponent = match.opponentPlayer.name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Row(
                children: [
                  PlayerLabel(
                    index: match.currentPlayer,
                    text: S.turnOf(match.current.name),
                  ),
                  const Spacer(),
                  Text(match.category?.name ?? '', style: textTheme.bodySmall),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              const Align(alignment: Alignment.centerLeft, child: JokerBadge()),
              const SizedBox(height: AppSpacing.md - 4),
              Text(S.jokerTitle(opponent), style: textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(S.jokerSubtitle(opponent), style: textTheme.bodySmall),
              const SizedBox(height: AppSpacing.lg - 4),
              for (final q in options) ...[
                _OptionTile(
                  text: q.text,
                  selected: _picked == q.id,
                  onTap: () => setState(() => _picked = q.id),
                ),
                const SizedBox(height: AppSpacing.sm + 2),
              ],
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: PrimaryButton(
              label: S.jokerConfirm,
              onPressed: _picked == null
                  ? null
                  : () => ref
                        .read(localMatchControllerProvider.notifier)
                        .chooseJoker(_picked!),
            ),
          ),
        ),
      ],
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card - 4),
          border: Border.all(
            color: selected ? AppColors.gold : AppColors.surface,
            width: 2,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.card - 4),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: selected ? AppColors.gold : AppColors.outline,
                  ),
                  const SizedBox(width: AppSpacing.md - 2),
                  Expanded(
                    child: Text(
                      text,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
