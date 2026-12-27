import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge/main.dart';
import 'package:ridge/tasks.dart';

void main() {
  for (final width in [320.0, 390.0, 960.0, 1440.0]) {
    testWidgets('Theme changes preserve leads at width $width', (tester) async {
      if (width == 390) {
        tester.platformDispatcher.textScaleFactorTestValue = 1.25;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      }
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final t = Task(
        7,
        'A very long customer name for a narrow screen',
        'Thiruvananthapuram',
        Activity.waiting,
        DateTime.now().add(const Duration(days: 2)),
        true,
        [],
        heat: Heat.warm,
      );
      await tester.pumpWidget(RidgeApp(preview: [t]));
      await tester.pumpAndSettle();
      for (final theme in [Look.ocean, Look.clay, Look.lagoon]) {
        await tester.tap(
          width >= 980 ? find.text('Settings') : find.byTooltip('Settings'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Appearance'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(theme.label).last);
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(lookOf(tester.element(find.byType(Agenda))), theme);
        expect(find.text(t.name), findsOneWidget);
      }
      await tester.tap(find.text('Today').first);
      await tester.pumpAndSettle();
      expect(find.text('Follow-ups · 0'), findsOneWidget);
    });
  }
}
