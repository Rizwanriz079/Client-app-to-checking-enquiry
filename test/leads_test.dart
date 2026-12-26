import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge/tasks.dart';
import 'package:ridge/main.dart';

void main() {
  final now = DateTime(2026, 12, 26, 10);
  final hot = Task(
    1,
    'Anil',
    'Kochi',
    Activity.quoted,
    now,
    false,
    [],
    heat: Heat.hot,
  );
  test('Old records are unrated, new categories survive edits and storage', () {
    expect(Task.read(hot.toJson()..remove('heat')).heat, isNull);
    expect(
      Task.read(hot.update(Activity.waiting, now).toJson()).heat,
      Heat.hot,
    );
  });
  test('Evening check only for pending tasks, no duplicates after six', () {
    final later = hot.update(
      Activity.waiting,
      now,
      at: DateTime(2026, 12, 26, 19),
    );
    final tomorrow = hot.update(Activity.quoted, now);
    final list = [
      hot,
      later,
      tomorrow,
      hot.update(Activity.done, now),
      hot.update(Activity.rejected, now),
    ];
    expect(pendingFor(list, now), [hot, later]);
    expect(pendingFor(list, now, eveningOnly: true), [hot]);
    expect(schedule([hot], now).single.time, evening(now));
    expect(schedule([hot], evening(now)), isEmpty);
    expect(schedule([later], now).single.time, later.due);
    expect(schedule([hot.update(Activity.done, now)], now), isEmpty);
  });
  for (final size in [const Size(360, 740), const Size(1400, 900)]) {
    testWidgets('Dismiss to all leads and filter at $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final due = DateTime.now().subtract(const Duration(minutes: 5));
      final data = [
        Task(
          1,
          'Arun',
          'Kochi',
          Activity.enquiry,
          due,
          true,
          [],
          heat: Heat.hot,
        ),
        Task(
          2,
          'Asha',
          'Kollam',
          Activity.quoted,
          due,
          false,
          [],
          heat: Heat.cold,
        ),
      ];
      await tester.pumpWidget(MaterialApp(home: Agenda(preview: data)));
      await tester.pumpAndSettle();
      expect(find.text('Today & overdue · 2'), findsOneWidget);
      await tester.tap(find.text('View all leads'));
      await tester.pumpAndSettle();
      expect(find.text('Leads · 2'), findsOneWidget);
      await tester.tap(find.text('Hot 1'));
      await tester.pumpAndSettle();
      expect(find.text('Arun'), findsOneWidget);
      expect(find.text('Asha'), findsNothing);
      expect(pendingFor(data, DateTime.now()), hasLength(2));
    });
  }
}
