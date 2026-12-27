import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge/main.dart';

void main() {
  testWidgets('Only the owner gets team settings', (t) async {
    final team = Team('')
      ..state = {
        'role': 'Manager',
        'rights': ['view'],
      };
    await t.pumpWidget(
      MaterialApp(home: Scaffold(body: AdminTools(team, () {}))),
    );
    expect(find.text('Access control'), findsNothing);
    team.state['role'] = 'Super Admin';
    team.state['templates'] = {
      'Sales': {
        'Sales Manager': ['view', 'edit'],
      },
    };
    team.state['users'] = [
      {
        'id': 2,
        'role': 'Employee',
        'department': 'Sales',
        'active': 1,
        'name': 'Staff',
        'rights': '["view","title:Sales Manager"]',
      },
    ];
    await t.pumpWidget(
      MaterialApp(home: Scaffold(body: AdminTools(team, () {}))),
    );
    await t.tap(find.text('Access control'));
    await t.pumpAndSettle();
    await t.tap(find.text('Staff'));
    await t.pumpAndSettle();
    expect(find.text('Sales Manager'), findsWidgets);
    bool checked() => t
        .widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, 'Edit'))
        .value!;
    expect(checked(), isFalse);
    await t.tap(find.text('Use saved role permissions'));
    await t.pumpAndSettle();
    expect(checked(), isTrue);
  });
}
