import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quizzy/core/strings.dart';
import 'package:quizzy/core/utils/estimate_format.dart';
import 'package:quizzy/core/widgets/estimate_block.dart';

void main() {
  test('formatEstimate: ganze Zahlen, Komma und keine Nullen am Ende', () {
    expect(formatEstimate(12), '12');
    expect(formatEstimate(2.5), '2,5');
    expect(formatEstimate(2.50), '2,5');
    expect(formatEstimate(3.14159), '3,14');
    expect(formatEstimate(0.001), '0');
    expect(formatEstimate(-4), '-4');
  });

  Future<void> pump(WidgetTester tester, Widget child) =>
      tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

  testWidgets('EstimateInput: Komma wird als Dezimaltrenner gelesen', (
    tester,
  ) async {
    final values = <double>[];
    await pump(tester, EstimateInput(unit: 'km', onSubmit: values.add));
    await tester.enterText(find.byType(TextField), '1,5');
    await tester.tap(find.text(S.netEstimateSubmit));
    await tester.pump();
    expect(values, [1.5]);
  });

  testWidgets('EstimateInput: Text ohne Zahl wird ignoriert', (tester) async {
    final values = <double>[];
    await pump(tester, EstimateInput(unit: 'km', onSubmit: values.add));
    await tester.enterText(find.byType(TextField), 'viel');
    await tester.tap(find.text(S.netEstimateSubmit));
    await tester.pump();
    expect(values, isEmpty);
  });

  testWidgets('EstimateInput: Enter in der Eingabe sendet ebenfalls', (
    tester,
  ) async {
    final values = <double>[];
    await pump(tester, EstimateInput(unit: 'Jahre', onSubmit: values.add));
    await tester.enterText(find.byType(TextField), ' 1990 ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(values, [1990]);
  });

  testWidgets('EstimateVerdict zeigt Ausgang und Wartetext', (tester) async {
    await pump(
      tester,
      const EstimateVerdict(
        unit: 'km',
        guess: 2.5,
        correct: '3',
        won: null,
        waitingText: 'Warte auf den Gegner',
      ),
    );
    expect(find.text('Warte auf den Gegner'), findsOneWidget);
    expect(find.text(S.netEstimateYours('2,5', 'km')), findsOneWidget);

    await pump(
      tester,
      const EstimateVerdict(
        unit: 'km',
        guess: null,
        correct: '3',
        won: true,
        waitingText: 'egal',
      ),
    );
    expect(find.text(S.netEstimateNoAnswer), findsOneWidget);
    expect(find.text(S.netEstimateWon), findsOneWidget);

    await pump(
      tester,
      const EstimateVerdict(
        unit: 'km',
        guess: 9,
        correct: '3',
        won: false,
        waitingText: 'egal',
      ),
    );
    expect(find.text(S.netEstimateLost), findsOneWidget);
  });
}
