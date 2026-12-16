import 'package:flutter/foundation.dart' show ValueKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;
import 'package:quizzy/core/strings.dart';
import 'package:quizzy/core/widgets/answer_tile.dart';
import 'package:quizzy/domain/pool/question_pool.dart';
import 'package:quizzy/domain/solo/solo_engine.dart';
import 'package:quizzy/features/solo/solo_controller.dart';
import 'package:quizzy/features/solo/solo_game_screen.dart';

import '../../helpers/fixtures.dart';

QuestionPool _pool() => QuestionPool.fromSets([
  questionSet('s', [category('Geo', 12)]),
]);

Future<ProviderContainer> _pumpGame(WidgetTester tester, RunRule mode) async {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  container
      .read(soloControllerProvider.notifier)
      .start(rule: mode, names: const ['Du'], pool: _pool());
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: SoloGameScreen()),
    ),
  );
  await tester.pump();
  return container;
}

void main() {
  testWidgets('Survival geht nach einer richtigen Antwort weiter', (
    tester,
  ) async {
    final container = await _pumpGame(tester, RunRule.survival);
    final first = container.read(soloControllerProvider)!.run;
    final firstText = first.current!.question.text;
    expect(find.text(firstText), findsOneWidget);

    await tester.tap(
      find.byKey(ValueKey('answer-${first.current!.correctIndex}')),
    );
    await tester.pump(const Duration(milliseconds: 600));

    final second = container.read(soloControllerProvider)!.run;
    expect(second.index, 1);
    expect(find.text(second.current!.question.text), findsOneWidget);
    expect(find.text(S.soloStreak(1)), findsOneWidget);
  });

  testWidgets(
    'Survival zeigt nach einer falschen Antwort Weiter statt Autoweiter',
    (tester) async {
      final container = await _pumpGame(tester, RunRule.survival);
      final s = container.read(soloControllerProvider)!.run;
      final wrong = (s.current!.correctIndex + 1) % 4;

      await tester.tap(find.byKey(ValueKey('answer-$wrong')));
      await tester.pump(const Duration(milliseconds: 600));

      final after = container.read(soloControllerProvider)!.run;
      expect(after.index, 0, reason: 'Feedback bleibt stehen');
      expect(after.gameOver, isTrue);
      expect(find.text(S.next), findsOneWidget);
      expect(find.byType(AnswerTile), findsNWidgets(4));
    },
  );

  testWidgets('Blitzrunde zeigt die 60 Sekunden am Anfang', (tester) async {
    await _pumpGame(tester, RunRule.blitz);
    expect(find.text('60 s'), findsOneWidget);
    expect(find.text(S.soloBlitzPoints(0)), findsOneWidget);
  });
}
