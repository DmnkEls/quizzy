import 'package:go_router/go_router.dart';

import '../features/home/home_screen.dart';
import '../features/mode_select/mode_select_screen.dart';
import '../features/placeholder/placeholder_screen.dart';
import 'strings.dart';

/// Zentrale Routen (Plan Abschnitt 6). Jeder Screen ist vorerst ein Platzhalter.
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
      path: '/play/local/setup',
      builder: (context, state) =>
          const PlaceholderScreen(title: S.titleLocalSetup),
    ),
    GoRoute(
      path: '/play/local/category',
      builder: (context, state) =>
          const PlaceholderScreen(title: S.titleLocalCategory),
    ),
    GoRoute(
      path: '/play/local/joker',
      builder: (context, state) =>
          const PlaceholderScreen(title: S.titleLocalJoker),
    ),
    GoRoute(
      path: '/play/local/handover',
      builder: (context, state) =>
          const PlaceholderScreen(title: S.titleLocalHandover),
    ),
    GoRoute(
      path: '/play/local/question',
      builder: (context, state) =>
          const PlaceholderScreen(title: S.titleLocalQuestion),
    ),
    GoRoute(
      path: '/play/result',
      builder: (context, state) =>
          const PlaceholderScreen(title: S.titleResult),
      routes: [
        GoRoute(
          path: 'review',
          builder: (context, state) =>
              const PlaceholderScreen(title: S.titleReview),
        ),
      ],
    ),
    GoRoute(
      path: '/history',
      builder: (context, state) =>
          const PlaceholderScreen(title: S.titleHistory),
    ),
    GoRoute(
      path: '/sets',
      builder: (context, state) => const PlaceholderScreen(title: S.titleSets),
      routes: [
        GoRoute(
          path: 'import',
          builder: (context, state) =>
              const PlaceholderScreen(title: S.titleSetImport),
        ),
        GoRoute(
          path: ':id',
          builder: (context, state) =>
              const PlaceholderScreen(title: S.titleSetDetail),
        ),
      ],
    ),
    GoRoute(
      path: '/settings',
      builder: (context, state) =>
          const PlaceholderScreen(title: S.titleSettings),
    ),
  ],
);
