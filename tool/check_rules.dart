import '../lib/tasks.dart';
import '../lib/lead_rules.dart';

void main() {
  var n = 0;
  void check(Object? got, Object? expected, String label) {
    if (got != expected)
      throw StateError('$label expected $expected, got $got');
    n++;
  }

  final from = DateTime(2026, 12, 28);
  Heat classify(String s) => Heat.forStart(from, remarkDate(s, from)!);
  for (final e in {
    'Dealer within two weeks': 14,
    'Architect, four weeks': 28,
    '4 weeks': 28,
    '45 days': 45,
    'within 30 days': 30,
    '31 days': 31,
    '5 weeks': 35,
    '6 weeks': 42,
    '9 weeks': 63,
    '12 weeks': 84,
    '13 weeks': 91,
    '2.5 weeks': 18,
    'ഒരാഴ്ച': 7,
    'രണ്ടാഴ്ച': 14,
    'മൂന്നാഴ്ച': 21,
    'നാലാഴ്ച': 28,
    'ഒന്നര ആഴ്ച': 11,
    'രണ്ടര ആഴ്ച': 18,
    'അഞ്ചാഴ്ച': 35,
    'ആറാഴ്ച': 42,
    '45 ദിവസം': 45,
    '४५ दिन': 45,
    '4 வாரம்': 28,
    '4 weeks 3 days': 31,
  }.entries) {
    check(remarkDate(e.key, from), DateTime(2026, 12, 28 + e.value), e.key);
    check(
      classify(e.key),
      e.value <= 30
          ? Heat.hot
          : e.value <= 90
          ? Heat.warm
          : Heat.cold,
      e.key,
    );
  }
  for (final e in {
    'Architect': 'A',
    'Engineers': 'A',
    'Fabricator': 'A',
    'Freelancer': 'A',
    'Builders': 'A',
    'Contractor': 'A',
    'B2B': 'B',
    'Dealer': 'B',
    'ഡീലർ': 'B',
    'B to B': 'B',
    'Dealer B2B': 'B',
  }.entries) {
    final src = detectSources('${e.key}, within two weeks').single;
    check(leadGroup(src, false), e.value, e.key);
  }
  check(detectSources('architect and dealer').length, 2, 'ambiguous');
  check(detectSources('contract dealership').length, 0, 'substring');
  check(remarkDate('14 inch', from), null, 'sheet size');
  check(remarkDate('2 weeks or 45 days', from), null, 'ambiguous dates');
  check(classify('3 months'), Heat.warm, '3 months');
  check(classify('3 months 1 day'), Heat.cold, '3 months plus 1 day');
  for (final year in [2026, 2028]) {
    for (var month = 1; month <= 12; month++) {
      final date = DateTime(year, month + 1, 0);
      check(Heat.forStart(date, date.add(Duration(days: 30))), Heat.hot, '30');
      check(Heat.forStart(date, date.add(Duration(days: 31))), Heat.warm, '31');
      final end = remarkDate('3 months', date)!;
      check(Heat.forStart(date, end), Heat.warm, 'month end');
      check(
        Heat.forStart(date, end.add(Duration(days: 1))),
        Heat.cold,
        'after',
      );
    }
  }
  check(classify('above 3 months'), Heat.cold, 'above threshold');
  check(classify('after 30 days'), Heat.warm, 'after 30');
  check(classify('3 മാസം കഴിഞ്ഞ്'), Heat.cold, 'after three months');
  final saved = Task(
    1,
    'Test',
    '',
    Activity.enquiry,
    from,
    false,
    [],
    received: from,
    heat: Heat.cold,
    extras: {
      'source': 'Dealer',
      'expectedStart': remarkDate('9 weeks', from)!.toIso8601String(),
    },
  );
  final restored = Task.read(saved.toJson());
  check(restored.heat, Heat.warm, 'old heat');
  check(restored.categoryLabel, 'Category B · Dealer', 'report');
  print('$n checks passed');
}
