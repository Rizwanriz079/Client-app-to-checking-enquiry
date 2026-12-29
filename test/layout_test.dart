import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge/main.dart';

import 'ashcrest_test.dart' show Mock;

void main() {
  for (final width in [360, 960]) {
    testWidgets('Form order, date and source at $width', (t) async {
      t.view.physicalSize = Size(width.toDouble(), 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          theme: Look.lagoon.theme,
          home: Scaffold(body: Editor(id: 1)),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text(fullDay(DateTime.now())), findsOneWidget);
      expect(find.text('Enquiry source'), findsNothing);
      final button = find.byKey(const ValueKey('sourceButton'));
      expect(
        t.getTopLeft(find.text('Project')).dy,
        lessThan(t.getTopLeft(button).dy),
      );
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pumpAndSettle();
      expect(find.text('Enquiry source'), findsOneWidget);
      expect(
        t.getTopLeft(find.text('4h')).dy,
        t.getTopLeft(find.text('5h')).dy,
      );
      expect(t.takeException(), isNull);
    });
  }
  for (final mode in ['employees', 'access']) {
    testWidgets('Separate $mode directory', (t) async {
      final team = Mock();
      team.state['users'] = <Data>[
        {
          'id': 2,
          'role': 'Manager',
          'name': 'Dev',
          'department': 'Sales',
          'rights': ['view', 'voice'],
        },
      ];
      await t.pumpWidget(
        MaterialApp(
          home: Accounts(session: team, start: mode),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Add employee'), findsNothing);
      expect(find.text('Dev'), findsOneWidget);
      expect(
        find.textContaining('Voice on'),
        mode == 'access' ? findsOneWidget : findsNothing,
      );
    });
  }
  testWidgets('Two PDF styles and multi-page export', (t) async {
    final variants = <int>[];
    for (final modern in [false, true]) {
      final pages = QuotePage.layout(
        'Quotation — Ashcrest\nSample customer\nRoofing only · 400 sq ft\nEstimated total: ₹32,000',
        modern,
      );
      expect(pages.length, 1);
      final bytes = (await t.runAsync(() => quoteFile(pages)))!;
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(bytes.length, lessThan(200000));
      variants.add(bytes.length);
    }
    expect(variants.first, isNot(variants.last));
    expect(QuotePage.layout('Text\n' * 65, false).length, greaterThan(1));
  });
}
