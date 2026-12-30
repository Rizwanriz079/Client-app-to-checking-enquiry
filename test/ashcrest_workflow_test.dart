import 'package:flutter_test/flutter_test.dart';
import 'package:ridge/tasks.dart';
import 'package:ridge/lead_rules.dart';
import 'package:ridge/main.dart';

void main() {
  test('WhatsApp shortcut respects both admin controls',(){
    expect(allowLeadChat({},true,[]),isTrue);
    expect(allowLeadChat({},false,['view']),isFalse);
    expect(allowLeadChat({},false,['view','whatsapp']),isTrue);
    expect(allowLeadChat({'leadChat':false},true,[]),isFalse);
    expect(allowLeadChat({'leadChat':false},false,['view','whatsapp']),isFalse);
    expect(whatsappPhone('98765 43210'),'919876543210');
  });
  test('Calendar trend buckets use non-overlapping periods',(){
    final end=DateTime(2026,12,30);
    for(int span=0;span<3;span++){
      final bins=trendBins([],end,span);
      expect(bins.length,6);
      for(final b in bins){
        expect(bins.where((v)=>v.contains(b.start)).length,1);
        expect(b.contains(b.end),isFalse);
      }
      expect(bins.last.contains(end),isTrue);
    }
  });
  test('Remarks use days and calendar months', () {
    final date = DateTime(2026, 12, 30);
    for (final entry in {
      'within two weeks': Heat.hot,
      '4 weeks': Heat.hot,
      '30 days': Heat.hot,
      '45 days': Heat.warm,
      '3 months': Heat.warm,
      '4 months': Heat.cold,
    }.entries) {
      expect(Heat.forStart(date, remarkDate(entry.key, date)!), entry.value);
    }
    expect(detectSources('B2B'), {'B2B'});
    expect(detectSources('B2B dealer'), {'Dealer'});
    expect(leadGroup('Dealer', false), 'B');
  });
  test('Delegation is separate from work assignment', () {
    final team = Team('test')..state = {
      'department': 'Sales', 'role': 'Manager', 'rights': ['view', 'assign']
    };
    expect(team.canAddStaff, isFalse);
    team.state['rights'].add('add_staff');
    expect(team.canAddStaff, isTrue);
    team.state['role'] = 'Employee';
    expect(team.canAddStaff, isFalse);
  });
}

