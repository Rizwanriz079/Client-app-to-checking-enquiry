import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge/main.dart';
import 'package:ridge/tasks.dart';

import '../tool/check_rules.dart' as rules;

void main() {
  test('Lead windows and category rules', rules.main);
  testWidgets('Note drives category, heat and saved report label', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Task? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showModalBottomSheet<Task>(
                  context: ctx,
                  isScrollControlled: true,
                  builder: (_) => const Editor(id: 1),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(String label) async {
      final f = find.text(label).last;
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Future<void> enter(String label, String value) async {
      final f = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == label,
      );
      await tester.ensureVisible(f);
      await tester.enterText(f, value);
      await tester.pumpAndSettle();
    }

    await tap('Open');
    await enter('Client name', 'Asha');
    await enter('Activity note', 'Dealer within two weeks');
    expect(find.text('Category B · Dealer'), findsOneWidget);
    expect(find.text('Hot'), findsWidgets);
    await enter('Activity note', 'Architect and dealer, 4 weeks');
    expect(find.text('Confirm the source'), findsOneWidget);
    await enter('Activity note', 'Fabricator, 45 days');
    expect(find.text('Category A · Fabricator'), findsOneWidget);
    expect(find.text('Warm'), findsWidgets);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tap('Save enquiry');
    expect(result!.heat, Heat.warm);
    expect(result!.categoryLabel, 'Category A · Fabricator');
    expect(result!.history.first, contains('45 days'));
    final restored = Task.read(result!.toJson());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              LeadCategoryReport([restored]),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tap('Lead category report');
    expect(find.text('Category B · 0'), findsOneWidget);
    await tap('Category A · 1');
    expect(find.text('Asha'), findsOneWidget);
    expect(find.text('Category A · Fabricator · Warm'), findsOneWidget);
    expect(find.textContaining('Warm 1'), findsOneWidget);
  });
}
