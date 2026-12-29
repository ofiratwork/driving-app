import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sivuv/core/providers.dart';
import 'package:sivuv/features/scenarios/scenario_screen.dart';

void main() {
  test('exactly 2 scenarios are free; everything else is in the paid pack', () {
    final ids = (jsonDecode(File('assets/scenarios/index.json').readAsStringSync()) as List).cast<String>();
    final free = [
      for (final id in ids)
        if ((jsonDecode(File('assets/scenarios/$id.json').readAsStringSync()) as Map<String, dynamic>)['free'] == true) id,
    ];
    expect(free, hasLength(2), reason: 'free scenarios: $free');
  });

  testWidgets('opening a paid scenario directly shows the payment page', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      child: const MaterialApp(home: ScenarioScreen(id: 'parked_truck')),
    ));
    for (var i = 0; i < 50 && find.text('חבילת הטסט המעשי').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.text('חבילת הטסט המעשי'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('אני רוצה את החבילה'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('אני רוצה את החבילה'), findsOneWidget);
    // Says it's not built yet before the tap, and no made-up "was 59" price.
    expect(find.textContaining('עדיין בבנייה'), findsOneWidget);
    expect(find.textContaining('59'), findsNothing);

    // After the tap: no promise to notify, since no contact detail is collected.
    await tester.tap(find.text('אני רוצה את החבילה'));
    await tester.pump();
    expect(find.textContaining('הלחיצה שלך עוזרת'), findsOneWidget);
    expect(find.textContaining('נודיע'), findsNothing);
  });
}
