import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge/main.dart';
import 'package:ridge/tasks.dart';

Task lead(int scope, {bool ok = true}) => Task(
  scope,
  'Test',
  'Site',
  Activity.enquiry,
  DateTime(2026),
  false,
  [],
  phone: '9876543210',
  heat: Heat.hot,
  area: 400,
  rate: 80,
  labour: 100,
  extras: {
    'scope': scope,
    'fabrication': 200,
    'detailed': true,
    'size': 6,
    'cover': 5.2,
    'min': 800,
    'max': 1600,
    'source': 'Dealer',
    'b2b': true,
    'waNumber': '919876543210',
    'waConsent': ok,
  },
);
void main() {
  test('package prices', () {
    for (final scope in [1, 2, 3]) {
      final e = Estimate(lead(scope));
      expect(e.count, 77);
      expect(e.sheets, 36960);
      expect(e.work, [0, 40000, 120000][scope - 1]);
      expect(e.message, isNotEmpty);
    }
  });
  test('opt-out overrides duplicates', () {
    expect(audience([lead(1), lead(2, ok: false)], 'All', 'All', ''), isEmpty);
    expect(
      audience(
        [lead(1), lead(2)],
        'Category B',
        'Hot',
        'test',
        businessesOnly: true,
      ).length,
      1,
    );
    expect(audience([lead(1)], 'Category A', 'All', ''), isEmpty);
  });
  test('voice labels', () {
    for (final s in ['rate 80', 'നിരക്ക് ൮൦', 'दर ८०', 'விலை ௮௦']) {
      expect(spokenFields(s)['rate'], '80');
    }
  });
  testWidgets('compact editor and quotation', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    for (final screen in [
      const TemplateEditor({}, 'Test'),
      Quotation(client: lead(1), save: (_) async => true),
    ]) {
      await t.pumpWidget(MaterialApp(home: screen));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
  });
}
