import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/app.dart';
import 'package:quizzy/core/strings.dart';
import 'package:quizzy/core/router.dart';
import 'package:quizzy/core/theme/app_theme.dart';
import 'package:quizzy/core/theme/colors.dart';

void main() {
  testWidgets('Startseite zeigt Titel und drei Bereiche', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: QuizzyApp()));
    await tester.pumpAndSettle();

    expect(find.text(S.appName), findsWidgets);
    expect(find.text(S.homePlay), findsOneWidget);
    expect(find.text(S.homeSets), findsOneWidget);
    expect(find.text(S.homeHistory), findsOneWidget);
  });

  testWidgets(
    'Spielen öffnet die Spielerzahl mit Solo, Lokal, Duell und Party',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: QuizzyApp()));
      await tester.pumpAndSettle();

      await tester.tap(find.text(S.homePlay));
      await tester.pumpAndSettle();

      expect(find.text(S.playersTitle), findsOneWidget);
      expect(find.text(S.modeLocal), findsOneWidget);
      expect(find.text(S.modeDuel), findsOneWidget);
      expect(find.text(S.modeParty), findsOneWidget);
      expect(find.text(S.playersSolo), findsOneWidget);
      expect(find.text(S.playersLocal), findsOneWidget);
      expect(find.text('Bald verfügbar'), findsNothing);
    },
  );

  testWidgets('Unbekannte Route zeigt Fehlerseite mit Rückweg', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: QuizzyApp()));
    await tester.pumpAndSettle();

    appRouter.go('/gibt-es-nicht');
    await tester.pumpAndSettle();

    expect(find.text(S.notFound), findsWidgets);
    await tester.tap(find.text(S.backToHome));
    await tester.pumpAndSettle();
    expect(find.text(S.homePlay), findsOneWidget);
  });

  test('Theme nutzt Gold als Primärfarbe', () {
    expect(AppTheme.dark().colorScheme.primary, AppColors.gold);
  });
}
