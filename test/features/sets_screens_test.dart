import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart'
    show EditableText, ListView, Scrollable, ValueKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quizzy/app.dart';
import 'package:quizzy/core/navigation.dart';
import 'package:quizzy/core/router.dart';
import 'package:quizzy/core/strings.dart';
import 'package:quizzy/data/models/question_set.dart';
import 'package:quizzy/data/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fixtures.dart';

/// Keeps the sets in memory so screen tests need no file system.
class _MemorySets extends SetsNotifier {
  _MemorySets(this.initial);

  final List<QuestionSet> initial;

  @override
  Future<List<QuestionSet>> build() async => initial;

  @override
  Future<void> setEnabled(String id, bool enabled) async {
    state = AsyncData([
      for (final s in state.value!)
        s.id == id ? s.copyWith(enabled: enabled) : s,
    ]);
  }

  @override
  Future<void> save(QuestionSet set) async {
    final list = [...state.value!.where((s) => s.id != set.id), set];
    state = AsyncData(list);
  }
}

const _validJson = '''
{"format":"quizzy-set","version":1,"name":"Mein Set","categories":[
 {"name":"Tiere","icon":"pets","questions":[
  {"question":"Frage 1","correct":"A","wrong":["B","C","D"]},
  {"question":"Frage 2","correct":"A","wrong":["B","C","D"]},
  {"question":"Frage 3","correct":"A","wrong":["B","C","D"]},
  {"question":"Frage 4","correct":"A","wrong":["B","C","D"]},
  {"question":"Frage 5","correct":"A","wrong":["B","C","D"]}
 ]}
]}
''';

QuestionSet _default() => questionSet('default', [
  for (final n in ['A', 'B', 'C', 'D']) category(n, 12),
]).copyWith(isDefault: true);

QuestionSet _own() => questionSet('own', [category('X', 5)]);

Future<ProviderContainer> _open(
  WidgetTester tester,
  String location,
  List<QuestionSet> sets,
) async {
  SharedPreferences.setMockInitialValues({});
  final container = ProviderContainer(
    overrides: [setsProvider.overrideWith(() => _MemorySets(sets))],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const QuizzyApp()),
  );
  appRouter.go(location);
  await tester.pumpAndSettle();
  return container;
}

Future<void> _scrollToText(WidgetTester tester, String text) async {
  await tester.scrollUntilVisible(
    find.text(text),
    200,
    scrollable: find
        .descendant(
          of: find.byType(ListView).first,
          matching: find.byType(Scrollable),
        )
        .first,
  );
}

/// Scrolls the screen's list until [text] is built, then taps it.
Future<void> _scrollTap(WidgetTester tester, String text) async {
  await _scrollToText(tester, text);
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Letztes aktives Set lässt sich nicht deaktivieren', (
    tester,
  ) async {
    final c = await _open(tester, '/sets', [_default()]);
    await tester.tap(find.byKey(const ValueKey('set-switch-default')));
    await tester.pumpAndSettle();
    expect(find.text(S.setsKeepOne), findsOneWidget);
    expect(c.read(setsProvider).value!.single.enabled, isTrue);
  });

  testWidgets('Zweites Set kann deaktiviert werden', (tester) async {
    final c = await _open(tester, '/sets', [_default(), _own()]);
    await tester.tap(find.byKey(const ValueKey('set-switch-own')));
    await tester.pumpAndSettle();
    expect(c.read(setsProvider).value!.last.enabled, isFalse);
  });

  testWidgets('Standard-Set zeigt kein Löschen', (tester) async {
    await _open(tester, '/sets/default', [_default(), _own()]);
    expect(find.byTooltip(S.setsDelete), findsNothing);
    expect(find.text(S.setsCopyJson), findsOneWidget);
  });

  testWidgets(
    'Import: ungültiger Text zeigt Fehler, gültiger wird gespeichert',
    (tester) async {
      final c = await _open(tester, '/sets/import', [_default()]);

      await tester.enterText(
        find.byType(EditableText).first,
        'das ist kein JSON',
      );
      await tester.tap(find.text(S.importCheck));
      await tester.pumpAndSettle();
      expect(find.text(S.importErrors), findsOneWidget);
      expect(find.text(S.importErrorJson), findsOneWidget);
      expect(find.text(S.importSave), findsNothing);

      // Gültiger Text mit Code-Zaun und Erklärung davor.
      await tester.enterText(
        find.byType(EditableText).first,
        'Hier ist dein Set:\n```json\n$_validJson\n```\nViel Spaß!',
      );
      await tester.tap(find.text(S.importCheck));
      await tester.pumpAndSettle();
      await _scrollToText(tester, S.importSave);
      expect(find.text(S.importSave), findsOneWidget);
      expect(find.text(S.importPreview(5, 1)), findsOneWidget);

      await tester.tap(find.text(S.importSave));
      await tester.pumpAndSettle();
      final names = c.read(setsProvider).value!.map((s) => s.name);
      expect(names, contains('Mein Set'));
      expect(find.text(S.titleSets), findsOneWidget);
    },
  );

  testWidgets('Import: gleicher Name bekommt (2)', (tester) async {
    final c = await _open(tester, '/sets/import', [
      _default(),
      _own().copyWith(name: 'Mein Set'),
    ]);
    await tester.enterText(find.byType(EditableText).first, _validJson);
    await tester.tap(find.text(S.importCheck));
    await tester.pumpAndSettle();
    await _scrollTap(tester, S.importSave);
    expect(c.read(setsProvider).value!.last.name, 'Mein Set (2)');
  });

  testWidgets('Set kopieren legt Import-JSON in die Zwischenablage', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await _open(tester, '/sets/own', [_default(), _own()]);
    await tester.tap(find.text(S.setsCopyJson));
    await tester.pumpAndSettle();
    expect(copied, contains('"format": "quizzy-set"'));
    expect(find.text(S.setsCopied), findsOneWidget);
  });

  testWidgets('backToSets geht zurück, wenn die Set-Liste darunter liegt', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (c, s) => const Text('start')),
        GoRoute(path: '/sets', builder: (c, s) => const Text('liste')),
        GoRoute(
          path: '/sets/x',
          builder: (c, s) => Scaffold(
            body: TextButton(
              onPressed: () => backToSets(c),
              child: const Text('zurueck'),
            ),
          ),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    router.push('/sets');
    router.push('/sets/x');
    await tester.pumpAndSettle();

    await tester.tap(find.text('zurueck'));
    await tester.pumpAndSettle();

    expect(find.text('liste'), findsOneWidget);
    expect(router.canPop(), isTrue);
  });

  testWidgets('Set-Ansicht hat einen Zurück-Pfeil zur Set-Liste', (
    tester,
  ) async {
    await _open(tester, '/sets/own', [_default(), _own()]);
    await tester.tap(find.byTooltip(S.setsBack));
    await tester.pumpAndSettle();
    expect(appRouter.routeInformationProvider.value.uri.path, '/sets');
  });
}
