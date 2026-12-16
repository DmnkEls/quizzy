import 'package:material_ui/material_ui.dart';

import '../strings.dart';
import '../theme/colors.dart';
import '../theme/spacing.dart';

/// Visual states of an answer button.
enum AnswerTileState { idle, selected, correct, wrong, revealedCorrect }

/// One answer option. Colors and icon depend on [state].
class AnswerTile extends StatelessWidget {
  const AnswerTile({
    super.key,
    required this.text,
    this.state = AnswerTileState.idle,
    this.onTap,
  });

  final String text;
  final AnswerTileState state;
  final VoidCallback? onTap;

  Color get borderColor => switch (state) {
    AnswerTileState.idle => AppColors.surface,
    AnswerTileState.selected => AppColors.gold,
    AnswerTileState.correct => AppColors.turquoise,
    AnswerTileState.revealedCorrect => AppColors.turquoise,
    AnswerTileState.wrong => AppColors.coral,
  };

  Color get fillColor => switch (state) {
    AnswerTileState.correct => AppColors.turquoise.withValues(alpha: 0.16),
    AnswerTileState.wrong => AppColors.coral.withValues(alpha: 0.16),
    _ => AppColors.surface,
  };

  IconData? get icon => switch (state) {
    AnswerTileState.correct => Icons.check_circle,
    AnswerTileState.revealedCorrect => Icons.check_circle_outline,
    AnswerTileState.wrong => Icons.cancel,
    _ => null,
  };

  String? get semanticsHint => switch (state) {
    AnswerTileState.correct => S.answerCorrect,
    AnswerTileState.wrong => S.answerWrong,
    AnswerTileState.revealedCorrect => S.answerRightOne,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final iconData = icon;
    return Semantics(
      button: true,
      hint: semanticsHint,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        constraints: const BoxConstraints(minHeight: 60),
        decoration: BoxDecoration(
          color: fillColor,
          borderRadius: BorderRadius.circular(AppRadius.card - 4),
          border: Border.all(color: borderColor, width: 2),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.card - 4),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md + 2,
                vertical: AppSpacing.md - 2,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      text,
                      style: Theme.of(context).textTheme.bodyLarge
                          ?.copyWith(fontWeight: FontWeight.w500),
                    ),
                  ),
                  if (iconData != null)
                    Icon(iconData, color: borderColor, size: 26),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
