import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge/main.dart';
import 'package:ridge/tasks.dart';

class Mock extends Team {
  Mock() : super('') {
    state = {
      'uid': 1,
      'role': 'Super Admin',
      'rights': ['view', 'edit', 'delete'],
      'profile': {'company': 'Ashcrest Roofings'},
      'users': [
        {'id': 1, 'name': 'Riya'},
      ],
      'tasks': <Data>[
        for (final a in [
          Activity.enquiry,
          Activity.confirmed,
          Activity.done,
          Activity.rejected,
        ])
          {
            ...Task(
              a.index + 1,
              a.name,
              '',
              a,
              DateTime(2030),
              false,
              [],
              received: DateTime(2026, 1, a.index + 1),
            ).toJson(),
            '_owner': 1,
            '_rev': 1,
          },
      ],
    };
  }
  @override
  Future<Data> call(String path, [Data? body]) async => {'rev': 2};
}

void main() {
  test('Won excludes lost and open enquiries', () {
    final t = Mock();
    expect(t.leads.where(wonWork).length, 2);
    expect(
      reportLeads(
        t,
        DateTimeRange(start: DateTime(2026), end: DateTime(2026, 1, 1)),
      ).length,
      1,
    );
  });
  test('Archive, restore, purge and employee access', () async {
    final t = Mock(), row = Mock().activeRows.first;
    final a = Task.read({
      ...row,
      'extras': {'removedAt': '2026-12-29', 'removedBy': 'Owner'},
    });
    await t.save(a);
    expect(t.leads.length, 3);
    expect(plan(t.leads, DateTime(2029)).any((e) => e.task.id == a.id), false);
    final item = t.archivedRows.single;
    t.state['role'] = 'Employee';
    expect(t.archivedRows, isEmpty);
    await expectLater(t.recover(item, false), throwsStateError);
    await expectLater(t.save(a), throwsStateError);
    t.state['role'] = 'Super Admin';
    await t.recover(item, false);
    expect(t.leads.length, 4);
    expect(t.archivedRows, isEmpty);
    await t.save(a);
    await t.recover(t.archivedRows.single, true);
    expect(t.leads.length, 3);
    expect(t.archivedRows, isEmpty);
  });
  testWidgets(
    'Company dashboard has no settings controls and drills into jobs',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(MaterialApp(home: Accounts(session: Mock())));
      await tester.pumpAndSettle();
      expect(find.text('Company dashboard'), findsOneWidget);
      expect(find.text('Company settings'), findsNothing);
      expect(find.textContaining('50% conversion'), findsOneWidget);
      await tester.tap(find.text('2').first);
      await tester.pumpAndSettle();
      expect(find.text('confirmed'), findsOneWidget);
      expect(find.text('done'), findsOneWidget);
      expect(find.text('rejected'), findsNothing);
    },
  );
  testWidgets('Splash shows brand before setup', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AshSplash()));
    expect(find.text('Ashcrest'), findsOneWidget);
    expect(find.text('ROOFINGS'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
