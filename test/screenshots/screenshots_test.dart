import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/app.dart';
import 'package:quizzy/core/router.dart';
import 'package:quizzy/core/strings.dart';
import 'package:quizzy/data/models/match_record.dart';
import 'package:quizzy/data/models/player.dart';
import 'package:quizzy/data/models/question_set.dart';
import 'package:quizzy/data/providers.dart';
import 'package:quizzy/domain/match/match_config.dart';
import 'package:quizzy/domain/match/match_state.dart';
import 'package:quizzy/domain/pool/question_pool.dart';
import 'package:quizzy/features/local_match/local_match_controller.dart';
import 'package:quizzy/features/multiplayer/multiplayer_controller.dart';
import 'package:quizzy/features/multiplayer/transport/lan_transport.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fixtures.dart';

/// Erzeugt die Screenshots für die README. Läuft nur, wenn
/// QUIZZY_SCREENSHOT_DIR gesetzt ist, z. B.:
///   QUIZZY_SCREENSHOT_DIR=$PWD/docs/screenshots flutter test test/screenshots
/// Die Bilder entstehen aus der echten App mit Beispieldaten.

final _boundaryKey = GlobalKey();
final _dir = Platform.environment['QUIZZY_SCREENSHOT_DIR'];

class _FakeSets extends SetsNotifier {
  @override
  Future<List<QuestionSet>> build() async => [
    questionSet('default', [
      for (final n in [
        'Geografie',
        'Musik',
        'Geschichte',
        'Sport',
        'Film',
        'Natur',
      ])
        category(n, 12),
    ]),
  ];
}

class _EmptyHistory extends HistoryNotifier {
  @override
  Future<List<MatchRecord>> build() async => [];
}

class _MemoryHistory extends HistoryNotifier {
  @override
  Future<List<MatchRecord>> build() async => [];

  @override
  Future<void> add(MatchRecord record) async {
    await future;
    state = AsyncData([record, ...state.value ?? const []]);
  }
}

class _FakeNet extends NetController {
  _FakeNet(this._state);

  final NetState _state;

  @override
  NetState build() => _state;
}

/// Lädt die App-Schriften, sonst zeigt der Test-Renderer Ahem-Kästchen.
Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(rootBundle.load('assets/fonts/$f'));
    }
    await loader.load();
  }

  await load('Inter', [
    'Inter-Regular.ttf',
    'Inter-Medium.ttf',
    'Inter-SemiBold.ttf',
    'Inter-Bold.ttf',
  ]);
  // Material-Icons aus dem SDK, sonst zeigt der Test-Renderer Kästchen.
  final iconFont = File(
    '${Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter'}'
    '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ).readAsBytesSync();
  final icons = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.sublistView(iconFont)));
  await icons.load();

  await load('Sora', [
    'Sora-SemiBold.ttf',
    'Sora-Bold.ttf',
    'Sora-ExtraBold.ttf',
  ]);
}

Future<void> _pumpApp(
  WidgetTester tester,
  String location, {
  NetState? net,
}) async {
  tester.view.physicalSize = const Size(824, 1830); // 412 x 915 dp, 2x
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  SharedPreferences.setMockInitialValues({});
  final container = ProviderContainer(
    overrides: [
      setsProvider.overrideWith(_FakeSets.new),
      historyProvider.overrideWith(_EmptyHistory.new),
      if (net != null) netControllerProvider.overrideWith(() => _FakeNet(net)),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundaryKey,
      child: UncontrolledProviderScope(
        container: container,
        child: const QuizzyApp(),
      ),
    ),
  );
  appRouter.go(location);
  await tester.pump(const Duration(milliseconds: 900));
  await tester.pump(const Duration(milliseconds: 900));
}

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_boundaryKey),
    );
    final image = await boundary.toImage(pixelRatio: 1);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$_dir/$name.png').writeAsBytes(data!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> _tapText(WidgetTester tester, String text) async {
  if (find.text(text).evaluate().isEmpty) {
    await tester.scrollUntilVisible(find.text(text), 100);
  }
  await tester.ensureVisible(find.text(text).first);
  await tester.tap(find.text(text).first);
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

QuestionPool _pool() => QuestionPool.fromSets([
  questionSet('s', [
    for (final name in ['Geografie', 'Musik', 'Geschichte', 'Sport'])
      category(name, 12),
  ]),
]);

void main() {
  setUpAll(_loadFonts);

  testWidgets('Screenshot: Startseite', skip: _dir == null, (tester) async {
    await _pumpApp(tester, '/');
    await _shot(tester, 'home');
  });

  testWidgets('Screenshot: Match-Frage', skip: _dir == null, (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(
      overrides: [
        historyProvider.overrideWith(_MemoryHistory.new),
        setsProvider.overrideWith(_FakeSets.new),
      ],
    );
    addTearDown(container.dispose);
    container
        .read(localMatchControllerProvider.notifier)
        .start(
          players: const [
            Player(id: 'a', name: 'Lena'),
            Player(id: 'b', name: 'Tom'),
          ],
          pool: _pool(),
          config: const MatchConfig(timeLimitSeconds: 20),
          random: Random(7),
        );
    tester.view.physicalSize = const Size(824, 1830);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _boundaryKey,
        child: UncontrolledProviderScope(
          container: container,
          child: const QuizzyApp(),
        ),
      ),
    );
    appRouter.go('/play/local/game');
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 900));

    MatchState s() => container.read(localMatchControllerProvider)!;
    await _tapText(tester, s().categoryOptions.first.name);
    final option = s().jokerOptions[s().currentPlayer]!.first;
    await _tapText(tester, option.text);
    await _tapText(tester, S.jokerConfirm);
    await _tapText(tester, S.handoverConfirm('Tom'));
    final option2 = s().jokerOptions[s().currentPlayer]!.first;
    await _tapText(tester, option2.text);
    await _tapText(tester, S.jokerConfirm);
    expect(s().phase, MatchPhase.answering);
    await tester.pump(const Duration(seconds: 3));
    await _shot(tester, 'match');
  });

  testWidgets('Screenshot: Auswertung', skip: _dir == null, (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(
      overrides: [
        historyProvider.overrideWith(_MemoryHistory.new),
        setsProvider.overrideWith(_FakeSets.new),
      ],
    );
    addTearDown(container.dispose);
    container
        .read(localMatchControllerProvider.notifier)
        .start(
          players: const [
            Player(id: 'a', name: 'Lena'),
            Player(id: 'b', name: 'Tom'),
          ],
          pool: _pool(),
          config: const MatchConfig(),
          random: Random(7),
        );
    tester.view.physicalSize = const Size(824, 1830);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _boundaryKey,
        child: UncontrolledProviderScope(
          container: container,
          child: const QuizzyApp(),
        ),
      ),
    );
    appRouter.go('/play/local/game');
    await tester.pump(const Duration(milliseconds: 900));

    MatchState s() => container.read(localMatchControllerProvider)!;
    Future<void> pickJoker() async {
      final option = s().jokerOptions[s().currentPlayer]!.first;
      await _tapText(tester, option.text);
      await _tapText(tester, S.jokerConfirm);
    }

    await _tapText(tester, s().categoryOptions.first.name);
    await pickJoker();
    await _tapText(tester, S.handoverConfirm('Tom'));
    await pickJoker();
    for (var player = 0; player < 2; player++) {
      if (player == 1) await _tapText(tester, S.handoverConfirm('Lena'));
      for (var i = 0; i < 5; i++) {
        // Antwort 0 ist bei jeder Frage eine Mischung aus richtig und falsch.
        final answer = find.byKey(ValueKey('answer-${(i + player) % 2}'));
        await tester.ensureVisible(answer);
        await tester.tap(answer);
        await tester.pump(const Duration(milliseconds: 600));
        final last = i == 4 && s().currentPlayer == s().starter;
        await _tapText(tester, last ? S.toResult : S.next);
      }
    }
    expect(s().phase, MatchPhase.result);
    await tester.pump(const Duration(seconds: 2));
    await _shot(tester, 'result');
  });

  testWidgets('Screenshot: Lobby mit QR-Code', skip: _dir == null, (
    tester,
  ) async {
    const players = [NetPlayer('h', 'Lena'), NetPlayer('g', 'Tom')];
    const state = NetState(
      phase: NetPhase.lobby,
      isHost: true,
      selfId: 'h',
      mode: NetMode.duel,
      players: players,
      addresses: ['192.168.1.24'],
      port: lanDefaultPort,
      webUrl: 'http://192.168.1.24:$lanDefaultPort/',
    );
    await _pumpApp(tester, '/play/net/room', net: state);
    await _shot(tester, 'lobby');
  });
}
