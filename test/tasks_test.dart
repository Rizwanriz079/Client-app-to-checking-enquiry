import 'package:flutter_test/flutter_test.dart';
import 'package:ridge/tasks.dart';

void main() {
  final now = DateTime.utc(2026, 12, 23, 10);
  final t = Task(1, 'Client', 'Site', Activity.enquiry, now, true, []);
  test('activity auto times and close', () {
    for (final a in Activity.values) {
      final task = t.update(a, now);
      expect(
        task.due.difference(now).inHours,
        [4, 5, 13, 24, 36, 24, 24, 24, 24, 0, 0, 0][a.index],
      );
      expect(
        plan([task], now).isEmpty,
        [Activity.done, Activity.closed, Activity.rejected].contains(a),
      );
    }
  });
  test('snooze replaces old time, repeat and history survive storage', () {
    final x = t
        .update(Activity.quoted, now)
        .update(Activity.quoted, now, at: now.add(const Duration(hours: 4)));
    final y = Task.read(x.toJson());
    final alerts = plan([y], now);
    expect(y.history.length, 2);
    expect(alerts.first.time.difference(now).inHours, 4);
    expect(alerts[1].time.difference(now).inHours, 28);
    expect(alerts.length, 60);
    expect(plan([y], now), alerts);
  });
  test('missed reminder advances daily without replay', () {
    expect(
      plan([
        t,
      ], now.add(const Duration(hours: 49))).first.time.difference(now).inHours,
      72,
    );
    expect(
      plan([
        t.update(Activity.missed, now, daily: false),
      ], now.add(const Duration(hours: 6))),
      isEmpty,
    );
  });
  test('multiple clients get unique ids in chronological order', () {
    final b = Task(
      2,
      'Client B',
      '',
      Activity.quoted,
      now.add(const Duration(hours: 1)),
      true,
      [],
    );
    final alerts = plan([t, b], now);
    expect(alerts.first.task.id, 2);
    expect(alerts.map((a) => a.id).toSet().length, 60);
  });
}
