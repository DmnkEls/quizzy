import 'package:material_ui/material_ui.dart';

import '../strings.dart';
import '../theme/colors.dart';
import '../theme/spacing.dart';
import '../utils/estimate_format.dart';
import 'app_card.dart';
import 'primary_button.dart';

/// Typed guess of a Schätzfrage. Anything that is not a number is ignored.
class EstimateInput extends StatefulWidget {
  const EstimateInput({super.key, required this.unit, required this.onSubmit});

  final String unit;
  final ValueChanged<double> onSubmit;

  @override
  State<EstimateInput> createState() => _EstimateInputState();
}

class _EstimateInputState extends State<EstimateInput> {
  final TextEditingController _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final value = double.tryParse(_text.text.trim().replaceAll(',', '.'));
    if (value == null || !value.isFinite) return;
    widget.onSubmit(value);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        TextField(
          controller: _text,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textAlign: TextAlign.center,
          style: textTheme.headlineMedium?.copyWith(color: AppColors.gold),
          decoration: InputDecoration(
            hintText: S.netEstimateHint,
            suffixText: widget.unit,
          ),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: AppSpacing.md),
        PrimaryButton(
          label: S.netEstimateSubmit,
          icon: Icons.check,
          onPressed: _submit,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          S.netEstimateRule,
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
        ),
      ],
    );
  }
}

/// What the player typed, the correct value and the outcome. [won] `null`
/// while the outcome is still open.
class EstimateVerdict extends StatelessWidget {
  const EstimateVerdict({
    super.key,
    required this.unit,
    required this.guess,
    required this.correct,
    required this.won,
    required this.waitingText,
  });

  final String unit;
  final double? guess;
  final String correct;
  final bool? won;
  final String waitingText;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            guess == null
                ? S.netEstimateNoAnswer
                : S.netEstimateYours(formatEstimate(guess!), unit),
            style: textTheme.titleMedium,
          ),
          Text(
            S.netEstimateCorrect(correct, unit),
            style: textTheme.titleMedium?.copyWith(color: AppColors.gold),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            won == null
                ? waitingText
                : won!
                ? S.netEstimateWon
                : S.netEstimateLost,
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
