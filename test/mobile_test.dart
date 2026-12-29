import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge/main.dart';
import 'package:ridge/pdf_native.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'ashcrest_test.dart' show Mock;
import 'restored_test.dart' show lead;

void main() {
  for (final state in ['empty', 'registered', 'offline']) {
    testWidgets('Startup with database $state', (t) async {
      SharedPreferencesAsyncPlatform.instance = state == 'empty'
          ? InMemorySharedPreferencesAsync.withData({'ridgeCloud': '[]'})
          : InMemorySharedPreferencesAsync.empty();
      await t.pumpWidget(MaterialApp(home: Setup(lookup: () async {
        if (state == 'offline') throw Exception('Network unavailable');
        return state == 'empty';
      })));
      await t.pumpAndSettle();
      expect(t.widget<Accounts>(find.byType(Accounts)).start,
          state == 'empty' ? 'register' : 'login');
    });
  }

  for (final w in [320, 390, 430]) {
    testWidgets('Login tabs, lead, settings and reminder fit $w', (t) async {
      t.view.physicalSize = Size(w.toDouble(), 700);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({'ridgeCloud': '[]'});
      Future<void> show(Widget screen) async {
        await t.pumpWidget(MaterialApp(theme: Look.lagoon.theme, home: screen));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }

      await show(Setup(lookup: () async => false));
      expect(find.text('Admin'), findsOneWidget);
      for (final label in ['Employee', 'Admin']) {
        await t.tap(find.text(label));
        await t.pumpAndSettle();
        expect(find.byType(BackButton), findsNothing);
        expect(find.byType(AppBar), findsNothing);
      }
      await show(Agenda(preview: Mock().leads, team: Mock()));
      await t.tap(find.byTooltip('Settings'));
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Sign out'),
        ),
        findsNothing,
      );
      await t.scrollUntilVisible(
        find.text('Sign out'),
        350,
        scrollable: find.byType(Scrollable).last,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Sign out'));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      for (final task in [null, lead(1)]) {
        await show(
          Scaffold(
            body: Editor(key: UniqueKey(), task: task, id: 1),
          ),
        );
        await t.ensureVisible(find.text('Custom'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
    });
  }
  test('Spoken client fields and timing', () {
    final f = spokenFields(
      'name Asha phone 98765 43210 location Kochi area 400 note Dealer within two weeks',
    );
    expect(f['phone'], '9876543210');
    expect(f['name'], 'Asha');
    expect(f['site'], 'Kochi');
    expect(f['area'], '400');
    expect(f['note'], 'Dealer within two weeks');
  });
  testWidgets('Native media and catalogue bridge with simulated picker', (
    t,
  ) async {
    const channel = MethodChannel('ridge/media');
    final binary = Uint8List.fromList([1, 2, 3]);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => {
        'mime': {
          'photo': 'image/jpeg',
          'media': 'video/mp4',
          'catalogue': 'application/pdf',
        }[call.method],
        'bytes': binary,
        'text': 'Product: Tile\nSheet rate: ₹80\nSheet size: 6\nCoverage: 5.2',
      },
    );
    expect((await pickMedia(true))!.$1, 'image/jpeg');
    expect((await pickMedia(false))!.$1, 'video/mp4');
    final f = (await pickCatalogue())!;
    expect(f.$2, binary);
    expect(parseCatalogue(f.$3).single, {
      'name': 'Tile',
      'rate': '80',
      'size': '6',
      'coverage': '5.2',
    });
    expect(
      parseCatalogue('Tile|Roof|Red|80|300|6|5.2').single['colour'],
      'Red',
    );
    expect(
      parseCatalogue('Tile|Roof|Red|₹1,200 / sq ft|Rs. 300|6 sqft|5.2 sq ft')
          .single['rate'],
      '1200',
    );
    expect(parseCatalogue(''), isEmpty);
  });
}
