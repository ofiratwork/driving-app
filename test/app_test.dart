import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sivuv/app.dart';
import 'package:sivuv/core/providers.dart';

void main() {
  testWidgets('home renders in Hebrew, right-to-left', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      child: const SivuvApp(),
    ));
    // Asset loading (the 700 KB question bank) is real I/O, so give it real time.
    for (var i = 0; i < 50 && find.text('שיעור יומי').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.text('שיעור יומי'), findsOneWidget);
    // Scenarios load too; they sit below the fold on the 800x600 test screen.
    for (var i = 0; i < 50 && find.text('כיכר בשעת עומס', skipOffstage: false).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    await tester.scrollUntilVisible(find.text('כיכר בשעת עומס'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('כיכר בשעת עומס'), findsOneWidget);
    expect(Directionality.of(tester.element(find.text('שיעור יומי'))), TextDirection.rtl);
  });
}
