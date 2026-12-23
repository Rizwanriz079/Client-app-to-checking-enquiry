import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge/main.dart';
import 'package:ridge/tasks.dart';

void main() {
  final client = Task(
    7,
    'Anil & Co',
    'Kochi #4',
    Activity.interested,
    DateTime(2030),
    true,
    [],
    area: 2500,
    phone: '98765 43210',
  );
  test('International number, encoded customer and totals', () {
    final e = Estimate(client);
    expect(e.link!.host, 'wa.me');
    expect(e.link!.path, '/919876543210');
    expect(e.link!.queryParameters['text'], e.message);
    expect(e.message, contains('₹9,62,500'));
    expect(e.message, contains('₹2,12,500'));
    expect(whatsappPhone('bad'), isNull);
    expect(whatsappPhone('+91 999'), isNull);
    expect(whatsappPhone('+971 50 123 4567'), '971501234567');
  });
  testWidgets(
    'External launch does not mark sent until explicit confirmation',
    (tester) async {
      tester.view.physicalSize = const Size(350, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Task? saved;
      Uri? opened;
      await tester.pumpWidget(
        MaterialApp(
          home: Quotation(
            client: client,
            save: (t) async {
              saved = t;
              return true;
            },
            openChat: (uri) async {
              opened = uri;
              return true;
            },
          ),
        ),
      );
      Future<void> tap(String label) async {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      await tester.enterText(find.byType(TextField).at(1), '1000');
      await tap('Preview quotation');
      await tap('Review WhatsApp message');
      await tap('Open WhatsApp');
      expect(saved!.stage, Activity.interested);
      expect(opened!.queryParameters['text'], contains('₹3,85,000'));
      await tap('I didn’t send it');
      expect(saved!.stage, Activity.interested);
      await tap('Open WhatsApp');
      await tap('I sent it · Mark as sent');
      expect(saved!.stage, Activity.quoted);
      expect(saved!.due.difference(DateTime.now()).inMinutes, closeTo(1440, 1));
    },
  );
}
