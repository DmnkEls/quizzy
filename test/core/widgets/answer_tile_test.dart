import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quizzy/core/theme/app_theme.dart';
import 'package:quizzy/core/theme/colors.dart';
import 'package:quizzy/core/widgets/answer_tile.dart';
import 'package:quizzy/core/widgets/joker_badge.dart';
import 'package:quizzy/core/strings.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.dark(),
    home: Scaffold(body: child),
  ),
);

void main() {
  const expectations = {
    AnswerTileState.idle: (AppColors.surface, null),
    AnswerTileState.selected: (AppColors.gold, null),
    AnswerTileState.correct: (AppColors.turquoise, Icons.check_circle),
    AnswerTileState.revealedCorrect: (
      AppColors.turquoise,
      Icons.check_circle_outline,
    ),
    AnswerTileState.wrong: (AppColors.coral, Icons.cancel),
  };

  for (final entry in expectations.entries) {
    testWidgets('AnswerTile ${entry.key.name}', (tester) async {
      await _pump(tester, AnswerTile(text: 'Wolga', state: entry.key));
      final tile = tester.widget<AnswerTile>(find.byType(AnswerTile));
      expect(tile.borderColor, entry.value.$1);
      final icon = entry.value.$2;
      if (icon == null) {
        expect(find.byType(Icon), findsNothing);
      } else {
        expect(find.byIcon(icon), findsOneWidget);
      }
    });
  }

  testWidgets('AnswerTile reports taps', (tester) async {
    var taps = 0;
    await _pump(tester, AnswerTile(text: 'Wolga', onTap: () => taps++));
    await tester.tap(find.text('Wolga'));
    expect(taps, 1);
  });

  testWidgets('JokerBadge shows the name', (tester) async {
    await _pump(tester, const JokerBadge(showDoublePoints: true));
    expect(
      find.text('${S.jokerName} · ${S.jokerDoublePoints}'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.bolt), findsOneWidget);
  });
}
