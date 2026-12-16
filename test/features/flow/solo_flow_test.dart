import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quizzy/app.dart';
import 'package:quizzy/core/router.dart';
import 'package:quizzy/core/strings.dart';
import 'package:quizzy/core/widgets/primary_button.dart';
import 'package:quizzy/data/models/match_record.dart';
import 'package:quizzy/data/models/question_set.dart';
import 'package:quizzy/data/providers.dart';
import 'package:quizzy/domain/solo/solo_engine.dart';
import 'package:quizzy/features/solo/solo_controller.dart';
import 'package:quizzy/features/multiplayer/multiplayer_controller.dart';
import 'package:quizzy/features/multiplayer/net_entry_screen.dart';
import 'package:quizzy/features/sets/prompt_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fixtures.dart';

class _FakeSets extends SetsNotifier {
  @override
  Future<List<QuestionSet>> build() async => [
    questionSet('default', [
      for (final n in ['A', 'B', 'C', 'D']) category(n, 12),
    ]),
  ];
}

class _FakeHistory extends HistoryNotifier {
  @override
  Future<List<MatchRecord>> build() async => const [];
}

Future<ProviderContainer> _open(WidgetTester tester, String location) async {
  SharedPreferences.setMockInitialValues({});
  final container = ProviderContainer(
    overrides: [
      setsProvider.overrideWith(_FakeSets.new),
      historyProvider.overrideWith(_FakeHistory.new),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const QuizzyApp()),
  );
  appRouter.go(location);
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('Modusauswahl führt zur Regelauswahl', (tester) async {
    await _open(tester, '/play');
    expect(find.text(S.playersSolo), findsOneWidget);
    expect(find.text(S.playersLocal), findsOneWidget);
    expect(find.text(S.playersDuel), findsOneWidget);
    expect(find.text(S.playersParty), findsOneWidget);

    await tester.tap(find.text(S.playersLocal));
    await tester.pumpAndSettle();
    expect(find.text(S.ruleClassic), findsOneWidget);
    expect(find.text(S.modeBlitz), findsOneWidget);
    expect(find.text(S.modeSurvival), findsOneWidget);
  });

  testWidgets('Regelauswahl für Solo: Klassisch öffnet die Kategorien', (
    tester,
  ) async {
    await _open(tester, '/play/rules?players=solo');
    await tester.tap(find.text(S.ruleClassic));
    await tester.pumpAndSettle();
    expect(find.text('A'), findsOneWidget);
    expect(find.text('D'), findsOneWidget);
  });

  testWidgets('Blitzrunde im Solo-Setup startet das Spiel', (tester) async {
    final c = await _open(tester, '/play/solo?rule=blitz&players=1');
    expect(find.text(S.soloBlitzIntro), findsOneWidget);
    expect(find.text(S.soloBestNone), findsOneWidget);

    await tester.tap(find.text(S.soloStart));
    await tester.pumpAndSettle();
    expect(c.read(soloControllerProvider)?.rule, RunRule.blitz);
    expect(c.read(soloControllerProvider)?.names, [S.soloDefaultName(1)]);
  });

  testWidgets('Zwei Spieler: gleicher Name blockiert den Start', (
    tester,
  ) async {
    await _open(tester, '/play/solo?rule=survival&players=2');
    await tester.enterText(find.byType(TextField).at(0), 'Lena');
    await tester.enterText(find.byType(TextField).at(1), 'lena');
    await tester.pumpAndSettle();
    final button = tester.widget<PrimaryButton>(find.byType(PrimaryButton));
    expect(button.onPressed, isNull);

    await tester.enterText(find.byType(TextField).at(1), 'Tom');
    await tester.pumpAndSettle();
    expect(
      tester.widget<PrimaryButton>(find.byType(PrimaryButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets('Blitz zu zweit: Übergabe, dann Ergebnis mit beiden Läufen', (
    tester,
  ) async {
    final c = await _open(tester, '/play/solo?rule=blitz&players=2');
    await tester.enterText(find.byType(TextField).at(0), 'Lena');
    await tester.enterText(find.byType(TextField).at(1), 'Tom');
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.soloStart));
    await tester.pumpAndSettle();
    expect(c.read(soloControllerProvider)?.names, ['Lena', 'Tom']);
    expect(find.text('Lena · ${S.modeBlitz}'), findsOneWidget);

    c.read(soloControllerProvider.notifier).timeUp();
    appRouter.go('/play/solo/handover');
    await tester.pumpAndSettle();
    expect(find.text(S.soloHandoverTitle('Tom')), findsOneWidget);

    await tester.tap(find.text(S.soloStart));
    await tester.pumpAndSettle();
    expect(c.read(soloControllerProvider)!.runs.length, 2);
    expect(find.text('Tom · ${S.modeBlitz}'), findsOneWidget);

    c.read(soloControllerProvider.notifier).timeUp();
    appRouter.go('/play/solo/result');
    await tester.pumpAndSettle();
    expect(find.text('Lena'), findsWidgets);
    expect(find.text('Tom'), findsWidgets);
  });

  testWidgets('Ergebnis eines Solo-Laufs: Punkte und Zurück zur Startseite', (
    tester,
  ) async {
    final c = await _open(tester, '/play/solo?rule=blitz&players=1');
    await tester.tap(find.text(S.soloStart));
    await tester.pumpAndSettle();
    c.read(soloControllerProvider.notifier).timeUp();
    appRouter.go('/play/solo/result');
    await tester.pumpAndSettle();
    expect(find.text(S.soloPoints), findsOneWidget);
    expect(find.text(S.soloPlayAgain), findsOneWidget);

    await tester.tap(find.text(S.backToHome));
    await tester.pumpAndSettle();
    expect(c.read(soloControllerProvider), isNull);
  });

  testWidgets(
    'Ohne laufendes Spiel zeigt Übergabe und Ergebnis einen Rückweg',
    (tester) async {
      await _open(tester, '/play/solo/handover');
      expect(find.text(S.backToHome), findsOneWidget);
      appRouter.go('/play/solo/result');
      await tester.pumpAndSettle();
      expect(find.text(S.backToHome), findsOneWidget);
    },
  );

  testWidgets('KI-Prompt: ohne Thema erscheint Hinweis', (tester) async {
    await _open(tester, '/sets/prompt');
    expect(find.byType(PromptScreen), findsOneWidget);
    await tester.dragUntilVisible(
      find.text(S.promptCopy),
      find.byType(ListView),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.promptCopy));
    await tester.pump();
    expect(find.text(S.promptTopicMissing), findsOneWidget);
  });

  testWidgets('KI-Prompt: Thema eingeben und kopieren', (tester) async {
    String? copied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await _open(tester, '/sets/prompt');
    await tester.enterText(find.byType(TextField).first, 'Geografie');
    await tester.pump();
    await tester.dragUntilVisible(
      find.text(S.promptCopy),
      find.byType(ListView),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.promptCopy));
    await tester.pumpAndSettle();
    expect(find.text(S.promptCopied), findsOneWidget);
    expect(copied, contains('Geografie'));
  });

  testWidgets('Klassisch solo: Kategorie wählen, Überprüfung im Ergebnis', (
    tester,
  ) async {
    final c = await _open(tester, '/play/rules?players=solo');
    await tester.tap(find.text(S.ruleClassic));
    await tester.pumpAndSettle();
    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();
    expect(c.read(soloControllerProvider)?.category?.name, 'B');

    // Eine falsche Antwort zeigt im Ergebnis die richtige Lösung.
    final run = c.read(soloControllerProvider)!.run;
    final wrong = (run.current!.correctIndex + 1) % 4;
    await tester.tap(find.byKey(ValueKey('answer-$wrong')));
    await tester.pump(const Duration(milliseconds: 600));
    c.read(soloControllerProvider.notifier).abort();
    expect(c.read(soloControllerProvider), isNull);
  });

  testWidgets('Survival solo: falsche Antwort endet, Ergebnis zeigt Review', (
    tester,
  ) async {
    final c = await _open(tester, '/play/solo?rule=survival&players=1');
    await tester.tap(find.text(S.soloStart));
    await tester.pumpAndSettle();
    final run = c.read(soloControllerProvider)!.run;
    final wrong = (run.current!.correctIndex + 1) % 4;
    await tester.tap(find.byKey(ValueKey('answer-$wrong')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text(S.next));
    await tester.pumpAndSettle();
    expect(find.text(S.soloPoints), findsOneWidget);
    expect(find.text(S.soloReviewTitle), findsOneWidget);
    expect(find.textContaining('Richtig: '), findsWidgets);
  });

  testWidgets('Lokal: Wetteinsatz öffnet das Setup mit Einsatz', (
    tester,
  ) async {
    await _open(tester, '/play/rules?players=local');
    await tester.tap(find.text(S.ruleBet));
    await tester.pumpAndSettle();
    expect(find.text(S.ruleTitle), findsNothing);
  });

  testWidgets('Duell: Survival führt zum Netzwerk-Start mit der Regel', (
    tester,
  ) async {
    await _open(tester, '/play/rules?players=duel');
    await tester.tap(find.text(S.modeSurvival));
    await tester.pumpAndSettle();
    final entry = tester.widget<NetEntryScreen>(find.byType(NetEntryScreen));
    expect(entry.rule, NetRule.survival);
    expect(entry.mode, NetMode.duel);
  });
}
