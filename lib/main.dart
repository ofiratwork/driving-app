import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/flags.dart';
import 'core/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
  // The denominator for the fake-door test: how many people opened the app.
  container.read(analyticsProvider).log('app_open', {'unlock_all': kUnlockAll});
  runApp(UncontrolledProviderScope(container: container, child: const SivuvApp()));
}
