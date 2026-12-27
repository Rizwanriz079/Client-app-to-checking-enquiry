import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ridge/main.dart';
import 'package:ridge/tasks.dart';

void main() {
  testWidgets('Quote updates, snoozes and closes at narrow width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final t = Task(
      1,
      'Shashidhar',
      'Gundlupet',
      Activity.quoted,
      DateTime.now().subtract(const Duration(hours: 2)),
      true,
      [],
    );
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
                  builder: (_) => Editor(task: t, id: 1),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(String label) async {
      await tester.ensureVisible(find.text(label).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    await tap('Open');
    await tap('4 hours');
    await tap('Save reminder');
    expect(result!.due.difference(DateTime.now()).inMinutes, closeTo(240, 1));
    await tap('Open');
    await tap('Close enquiry');
    await tap('Confirm');
    expect(result!.open, false);
  });
}
