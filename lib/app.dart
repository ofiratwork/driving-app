import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme.dart';
import 'features/home/home_screen.dart';
import 'features/practical/practical_pack_screen.dart';
import 'features/scenarios/scenario_screen.dart';
import 'features/theory/quiz_screen.dart';

final router = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
    GoRoute(
      path: '/quiz/:mode',
      builder: (_, s) => QuizScreen(mode: QuizMode.values.byName(s.pathParameters['mode']!)),
    ),
    GoRoute(path: '/scenario/:id', builder: (_, s) => ScenarioScreen(id: s.pathParameters['id']!)),
    GoRoute(path: '/pack', builder: (_, _) => const PracticalPackScreen()),
  ],
);

class SivuvApp extends StatelessWidget {
  const SivuvApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'סיבוב',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // Hebrew only in v1. The locale makes every widget lay out right-to-left.
      locale: const Locale('he', 'IL'),
      supportedLocales: const [Locale('he', 'IL')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
    );
  }
}
