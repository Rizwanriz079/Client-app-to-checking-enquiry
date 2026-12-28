import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ridge/main.dart';
import 'package:ridge/tasks.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  test('catalogue draft reads labelled values and rows', () {
    final rows = parseCatalogue(
      'Name: Tile\nColour: Red\nRate: ₹1,200\nSlate|Roof|Grey|80|300|6|5.2',
    );
    expect(rows.first['rate'], '1200');
    expect(rows.last['coverage'], '5.2');
  });
  for (final width in [320.0, 412.0, 1100.0]) {
    testWidgets('Employee login at $width', (t) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      await t.binding.setSurfaceSize(Size(width, 740));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(const MaterialApp(home: Accounts()));
      await t.pumpAndSettle();
      await t.tap(find.text('Employee'));
      await t.pumpAndSettle();
      expect(find.text('Activate employee account'), findsNothing);
      expect(find.textContaining('Use your work email'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
    testWidgets('Module switches, stage and product at $width', (t) async {
      await t.binding.setSurfaceSize(Size(width, 720));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final team = (await t.runAsync(
        () async => CloudTeam('https://test.invalid', 'test'),
      ))!;
      team.db.auth.stopAutoRefresh();
      addTearDown(team.db.dispose);
      for (final on in [false, true]) {
        team.state = {
          'profile': {'quality': on, 'quotations': on},
          'rights': ['view'],
          'role': 'Super Admin',
        };
        for (final stage in [Activity.enquiry, Activity.quality]) {
          final task = Task(
            1,
            'Client',
            'Site',
            stage,
            DateTime.now().add(const Duration(days: 1)),
            true,
            [],
          );
          await t.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Editor(key: UniqueKey(), task: task, id: 1, team: team),
              ),
            ),
          );
          await t.pumpAndSettle();
          expect(
            find.text('Quality inspection'),
            on && stage == Activity.quality ? findsOneWidget : findsNothing,
          );
          expect(find.text('Quotation'), on ? findsOneWidget : findsNothing);
          if (on && stage == Activity.quality) {
            await t.ensureVisible(find.text('Quality inspection'));
            await t.pumpAndSettle();
            await t.tap(find.text('Quality inspection'));
            await t.pumpAndSettle();
            expect(find.text('Leak test recorded'), findsOneWidget);
          }
          expect(t.takeException(), isNull);
        }
      }
      await t.pumpWidget(
        MaterialApp(
          home: ProductPage(team: team, item: const {'rate': 80, 'size': 6}),
        ),
      );
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('Save product'),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Material per sheet'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
