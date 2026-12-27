import 'package:flutter_test/flutter_test.dart';
import 'package:ridge/main.dart';
import 'package:ridge/tasks.dart';

void main() {
  test('Ashcrest sheet cost, frame, transport and draft persistence', () {
    final t = sampleLeads().first;
    final e = Estimate(
      Task.read(t.update(Activity.quoted, DateTime.now()).toJson()),
    );
    expect(e.count, 77);
    expect(e.sheets, 36960);
    expect(e.work, 120000);
    expect(e.range, '₹1,57,760 – ₹1,58,560');
    expect(e.message, contains('26 December 2026'));
    expect(e.message, isNot(contains('excluded')));
    expect(Estimate(Task.read({...t.toJson(), 'area': 52})).count, 10);
    expect(Estimate(sampleLeads()[1]).message, contains('₹9,62,500'));
  });
}
