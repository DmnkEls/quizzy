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
import 'package:quizzy/features/local_match/local_match_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fixtures.dart';

class _FakeSets extends SetsNotifier {
  @override
  Future<List<QuestionSet>> build() async => [
    questionSet('default', [
      for (final n in ['A', 'B', 'C', 'D']) category(n, 12),
    ]),
  ];
}

class _FakeHistory extends HistoryNotifier {
  _FakeHistory(this.records);

  final List<MatchRecord> records;

  @override
  Future<List<MatchRecord>> build() async => records;

  @override
  Future<void> clear() async => state = const AsyncData([]);
}

MatchRecord _record() => MatchRecord(
  id: 'r1',
  playedAt: DateTime(2026, 12, 14, 18, 5),
  mode: MatchRecord.modeLocal,
  categoryName: 'Geografie',
  winnerName: 'Lena',
  results: const [
    PlayerResult(
      name: 'Lena',
      correct: 4,
      wrong: 1,
      points: 5,
      totalTimeMs: 20000,
    ),
    PlayerResult(name: 'Tom', correct: 2, wrong: 3, points: 2, totalTimeMs: 1),
  ],
);

Future<ProviderContainer> _open(
  WidgetTester tester,
  String location, {
  List<MatchRecord> history = const [],
  Map<String, Object> prefs = const {},
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final container = ProviderContainer(
    overrides: [
      setsProvider.overrideWith(_FakeSets.new),
      historyProvider.overrideWith(() => _FakeHistory(history)),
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

PrimaryButton _startButton(WidgetTester tester) => tester.widget(
  find.ancestor(
    of: find.text(S.setupStart),
    matching: find.byType(PrimaryButton),
  ),
);

void main() {
  testWidgets('Setup: Start erst mit zwei Namen möglich', (tester) async {
    final c = await _open(tester, '/play/local/setup');
    expect(_startButton(tester).onPressed, isNull);

    await tester.enterText(find.byKey(const ValueKey('player-name-0')), 'Lena');
    await tester.enterText(find.byKey(const ValueKey('player-name-1')), 'Tom');
    await tester.pumpAndSettle();
    expect(_startButton(tester).onPressed, isNotNull);

    await tester.ensureVisible(find.text(S.setupStart));
    await tester.tap(find.text(S.setupStart));
    await tester.pumpAndSettle();
    expect(c.read(localMatchControllerProvider), isNotNull);
    expect(find.text(S.categoryTitle), findsOneWidget);
  });

  testWidgets('Verlauf: leerer Zustand', (tester) async {
    await _open(tester, '/history');
    expect(find.text(S.historyEmpty), findsOneWidget);
  });

  testWidgets('Verlauf: Eintrag und Löschen', (tester) async {
    await _open(tester, '/history', history: [_record()]);
    expect(find.text('Lena vs. Tom'), findsOneWidget);
    expect(find.text(S.historyWin('Lena')), findsOneWidget);
    expect(find.text('5 : 2'), findsOneWidget);

    await tester.tap(find.byTooltip(S.historyClear));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.historyClear).last);
    await tester.pumpAndSettle();
    expect(find.text(S.historyEmpty), findsOneWidget);
  });

  testWidgets('Einstellungen: Zeitlimit wird gespeichert', (tester) async {
    final c = await _open(tester, '/settings');
    expect(find.text(S.appVersion), findsOneWidget);

    await tester.tap(find.text(S.settingsNoLimit));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).value?.timeLimitSeconds, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('time_limit_seconds'), 0);
  });
}
