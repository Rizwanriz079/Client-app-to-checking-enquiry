import 'package:ridge/tasks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge/main.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class TestTeam extends Team {
  TestTeam() : super('') {
    state = {
      'role': 'Super Admin',
      'profile': {'company': 'Test'},
    };
  }
  Data? invitation;
  @override
  Future<Data> call(String path, [Data? body]) async {
    expect(path, 'invite');
    invitation = body;
    return {};
  }

  @override
  Future<void> load() async {}
}

Future<void> press(WidgetTester t, String text) async {
  final f = text == 'Edit'
      ? find.text(text)
      : find.widgetWithText(FilledButton, text);
  for (int i = 0; i < 6 && f.evaluate().isEmpty; i++) {
    await t.drag(find.byType(ListView), const Offset(0, -340));
    await t.pumpAndSettle();
  }
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('Company and owner are separate and Back keeps input', (t) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(const MaterialApp(home: Accounts(start: 'register')));
    await t.pumpAndSettle();
    await press(t, 'Next');
    await t.drag(find.byType(ListView), const Offset(0, 400));
    await t.pumpAndSettle();
    expect(find.text('Step 1 of 5'), findsOneWidget);
    for (final item in {
      'company': 'Ridge',
      'address': 'Kerala',
      'phone': '9999999999',
      'email': 'test@example.org',
    }.entries) {
      await t.enterText(find.byKey(ValueKey(item.key)), item.value);
    }
    await press(t, 'Next');
    expect(find.text('Step 2 of 5'), findsOneWidget);
    expect(find.text('Company name'), findsNothing);
    expect(find.text('Sign in'), findsNothing);
    expect(find.text('Activate employee account'), findsNothing);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Kerala'), findsOneWidget);
  });
  testWidgets('Invite uses a saved department role with its permissions', (
    t,
  ) async {
    final team = TestTeam();
    await t.pumpWidget(MaterialApp(home: TeamSetup(team: team)));
    await t.enterText(find.byType(TextField), 'Retail');
    await press(t, 'Next');
    expect(find.text('Employee email'), findsNothing);
    expect(find.text('Sales'), findsNothing);
    await t.enterText(find.byType(TextField), 'Sales Manager');
    await press(t, 'Edit');
    await press(t, 'Save role & continue');
    expect(find.text('Employee email'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Test');
    await t.enterText(find.byType(TextField).last, 'staff@example.org');
    await press(t, 'Add employee');
    expect(team.invitation?['department'], 'Retail');
    expect(team.invitation?['role'], 'Sales Manager');
    expect(team.invitation?['rights'], ['view', 'edit']);
  });

  test('Role titles do not grant manager privileges', () {
    final data = encodeStaff({
      'role': 'Sales Manager',
      'rights': ['view', 'unknown'],
    });
    expect(data['role'], 'Employee');
    expect(staffTitle(data), 'Sales Manager');
    expect(data['rights'], ['view', 'title:Sales Manager']);
    expect(
      () => encodeStaff({
        'role': 'Super Admin',
        'rights': ['view'],
      }),
      throwsException,
    );
  });
  test('month boundaries', () {
    final start = DateTime(2026, 1, 31);
    expect(Heat.forStart(start, DateTime(2026, 2, 28)), Heat.hot);
    expect(Heat.forStart(start, DateTime(2026, 3, 31)), Heat.warm);
    expect(Heat.forStart(start, DateTime(2026, 4, 1)), Heat.cold);
  });
  testWidgets('Multiple departments start with no predefined roles', (t) async {
    final team = TestTeam();
    await t.pumpWidget(MaterialApp(home: TeamSetup(team: team)));
    for (final d in ['Sales', 'Site']) {
      await t.enterText(find.byType(TextField), d);
      await t.tap(find.text('Add another department'));
      await t.pumpAndSettle();
    }
    expect(loadGroups(team), {'Sales': {}, 'Site': {}});
    await t.tap(find.text('Sales'));
    await t.pumpAndSettle();
    await press(t, 'Next');
    expect(find.text('Roles in Sales'), findsOneWidget);
    expect(find.text('Manager'), findsNothing);
  });
}

