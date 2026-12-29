import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge/main.dart';
import 'package:ridge/tasks.dart';

void main() {
  final now = DateTime.now();
  final today = DateUtils.dateOnly(now);
  final yesterday = DateTime(today.year, today.month, today.day - 1, 23, 59);
  final tomorrow = DateTime(today.year, today.month, today.day + 1, 10);
  final a = Task(
    1,
    'First',
    'Kochi',
    Activity.enquiry,
    tomorrow,
    false,
    [],
    received: yesterday,
    heat: Heat.hot,
  );
  final b = Task(
    2,
    'Second',
    'Kannur',
    Activity.quoted,
    yesterday,
    true,
    [],
    received: today,
    heat: Heat.cold,
  );
  test('Received date survives follow-up and last minute is included', () {
    final t = Task.read(
      a.update(Activity.waiting, now, contacted: true).toJson(),
    );
    expect(t.received, yesterday);
    expect(t.followed, now);
    expect(t.open, true);
    final period = DateTimeRange(
      start: DateUtils.dateOnly(yesterday),
      end: DateUtils.dateOnly(yesterday),
    );
    expect(inPeriod(t.enquiryDate, period), true);
    expect(inPeriod(today, period), false);
    final old = a.toJson()
      ..remove('received')
      ..['history'] = [
        '2026-03-20 10:00  ·  Waiting',
        '2026-01-10 16:00  ·  New enquiry',
      ];
    expect(Task.read(old).enquiryDate, DateTime(2026, 1, 10, 16));
  });
  test('Settings change defaults and evening delivery', () {
    final rules = Rules({'hot': 15, 'hour': 19, 'quoted': 300});
    expect(rules.delay(Activity.enquiry, Heat.hot), 15);
    expect(rules.quoteHours, 5);
    expect(schedule([a], today, hour: rules.hour).last.time.hour, 19);
    expect(schedule([a], today, hour: 0), hasLength(1));
  });
  for (final width in [320.0, 390.0, 768.0, 1024.0, 1440.0]) {
    testWidgets('Date filters and popup actions on $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, width == 320 ? 568 : 820);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f.last);
        await tester.pumpAndSettle();
        await tester.tap(f.last);
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(RidgeApp(preview: [a, b]));
      await tester.pumpAndSettle();
      expect(find.text('View all leads'), findsNothing);
      await tap(find.text('Tomorrow · 1'));
      await tap(
        find.descendant(of: find.byType(Dialog), matching: find.text('First')),
      );
      expect(find.byType(Editor), findsOneWidget);
      await tap(find.byType(CloseButton));
      await tap(find.text('All dates'));
      await tap(find.text('Yesterday'));
      expect(find.text('Leads · 1'), findsOneWidget);
      expect(find.text('Hot 1'), findsOneWidget);
      expect(find.text('Cold 0'), findsOneWidget);
      await tap(find.textContaining('Enquiry ·'));
      await tap(find.text('Reminder date'));
      await tap(find.text('Yesterday'));
      expect(find.text('Cold 1'), findsOneWidget);
      expect(find.text('Hot 0'), findsOneWidget);
      await tap(find.byTooltip('Clear dates'));
      expect(find.text('Leads · 2'), findsOneWidget);
      await tap(find.text('Today'));
      await tap(find.text('${tomorrow.day}'));
      expect(find.text('First'), findsOneWidget);
      expect(find.text('Second'), findsNothing);
    });
  }
}
