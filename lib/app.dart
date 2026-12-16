import 'package:material_ui/material_ui.dart';

import 'core/router.dart';
import 'core/theme/app_theme.dart';

/// Wurzel-Widget der App. Das Dark-Theme ist fest gesetzt (Plan Abschnitt 12).
class QuizzyApp extends StatelessWidget {
  const QuizzyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Quizzy',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.dark,
      routerConfig: appRouter,
    );
  }
}
