import 'package:go_router/go_router.dart';

import '../features/history/history_screen.dart';
import '../features/sets/import_screen.dart';
import '../features/sets/prompt_screen.dart';
import '../features/sets/set_detail_screen.dart';
import '../features/sets/sets_screen.dart';
import '../features/home/home_screen.dart';
import '../features/local_match/local_game_screen.dart';
import '../features/local_match/setup_screen.dart';
import '../features/multiplayer/multiplayer_controller.dart';
import '../features/multiplayer/net_entry_screen.dart';
import '../features/multiplayer/net_room_screen.dart';
import '../domain/solo/solo_engine.dart';
import '../features/solo/solo_game_screen.dart';
import '../features/solo/solo_handover_screen.dart';
import '../features/solo/solo_result_screen.dart';
import '../features/solo/solo_setup_screen.dart';
import '../features/mode_select/mode_select_screen.dart';
import '../features/placeholder/placeholder_screen.dart';
import '../features/result/result_screen.dart';
import '../features/result/review_screen.dart';
import '../features/settings/settings_screen.dart';
import 'strings.dart';

/// Zentrale Routen (Plan Abschnitt 6). Die Set-Verwaltung folgt in Schritt 3.
final GoRouter appRouter = GoRouter(
  initialLocation: '/',
  errorBuilder: (context, state) =>
      const PlaceholderScreen(title: S.notFound, showBackToHome: true),
  routes: [
    GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
    GoRoute(
      path: '/play',
      builder: (context, state) => const ModeSelectScreen(),
    ),
    GoRoute(
      path: '/play/rules',
      builder: (context, state) => RuleSelectScreen(
        players: state.uri.queryParameters['players'] ?? 'solo',
      ),
    ),
    GoRoute(
      path: '/play/solo',
      builder: (context, state) => SoloSetupScreen(
        rule: RunRule.parse(state.uri.queryParameters['rule']),
        players: state.uri.queryParameters['players'] == '2' ? 2 : 1,
      ),
    ),
    GoRoute(
      path: '/play/solo/game',
      builder: (context, state) => const SoloGameScreen(),
    ),
    GoRoute(
      path: '/play/solo/handover',
      builder: (context, state) => const SoloHandoverScreen(),
    ),
    GoRoute(
      path: '/play/solo/result',
      builder: (context, state) => const SoloResultScreen(),
    ),
    GoRoute(
      path: '/play/net',
      builder: (context, state) => NetEntryScreen(
        mode: NetMode.parse(state.uri.queryParameters['mode']),
        rule: NetRule.parse(state.uri.queryParameters['rule']),
      ),
    ),
    GoRoute(
      path: '/play/net/room',
      builder: (context, state) => const NetRoomScreen(),
    ),
    GoRoute(
      path: '/play/local/setup',
      builder: (context, state) =>
          SetupScreen(betting: state.uri.queryParameters['bet'] == '1'),
    ),
    GoRoute(
      path: '/play/local/game',
      builder: (context, state) => const LocalGameScreen(),
    ),
    GoRoute(
      path: '/play/result',
      builder: (context, state) => const ResultScreen(),
      routes: [
        GoRoute(
          path: 'review',
          builder: (context, state) => const ReviewScreen(),
        ),
      ],
    ),
    GoRoute(
      path: '/history',
      builder: (context, state) => const HistoryScreen(),
    ),
    GoRoute(
      path: '/sets',
      builder: (context, state) => const SetsScreen(),
      routes: [
        GoRoute(
          path: 'prompt',
          builder: (context, state) => const PromptScreen(),
        ),
        GoRoute(
          path: 'import',
          builder: (context, state) => const ImportScreen(),
        ),
        GoRoute(
          path: ':id',
          builder: (context, state) =>
              SetDetailScreen(id: state.pathParameters['id']!),
        ),
      ],
    ),
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsScreen(),
    ),
  ],
);
