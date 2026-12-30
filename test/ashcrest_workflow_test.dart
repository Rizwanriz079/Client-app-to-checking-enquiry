import 'dart:ui' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ridge/tasks.dart';
import 'package:ridge/lead_rules.dart';
import 'package:ridge/main.dart';

void main() {
  test("10000 repeating leads stay within capacity",(){final now=DateTime(2026,12,30,15);final tasks=List.generate(10000,(i)=>Task(i+1,"Customer","Site",Activity.enquiry,now.add(Duration(minutes:i+1)),true,[]));final planned=plan(tasks,now);expect(planned.length,60);expect(planned.last.task.id,60);expect(plan(tasks.take(1).toList(),now).last.id,159);});
  test("Gallery keeps legacy cover and ordered photos",(){expect(productPhotos({"photo":"a","photos":["a","b"]}),["a","b"]);expect(productPhotos({"photo":"x"}),["x"]);expect(productPhotos(null),isEmpty);});
  test("Evening check respects minutes and off",(){final now=DateTime(2026,12,30,15);final tasks=[Task(7,"Customer","Site",Activity.enquiry,now.add(const Duration(hours:3)),false,[])];expect(schedule(tasks,now,hour:18,minute:35).last.time,DateTime(2026,12,30,18,35));expect(schedule(tasks,now,hour:0).length,1);});
  test('10000 enquiries across six weekly buckets',(){
    final end=DateTime(2026,12,30);
    final tasks=List.generate(10000,(i)=>Task(i+1,'Client','Site',
      i.isEven ? Activity.confirmed : Activity.enquiry,end,false,[],
      received:end.subtract(Duration(days:i%35))));
    final bins=trendBins(tasks,end,1);
    expect(bins.fold<int>(0,(n,b)=>n+b.total),10000);
    expect(bins.fold<int>(0,(n,b)=>n+b.won),5000);
  });
  for(final width in [360.0,1280.0]){
    testWidgets('Lead layouts and quick actions at $width', (tester) async {
      tester.view.devicePixelRatio=1;
      tester.view.physicalSize=Size(width,900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final due=DateTime.now().add(const Duration(days:10));
      await tester.pumpWidget(RidgeApp(preview:[
        Task(1,'Customer','Calicut',Activity.enquiry,due,false,[],phone:'9876543210',heat:Heat.hot)
      ]));
      await tester.pump();
      for(final label in ['List view','Card view']){
        await tester.tap(find.byTooltip(label));
        await tester.pump(const Duration(milliseconds:300));
        expect(find.byTooltip('WhatsApp'),findsOneWidget);
        expect(find.byTooltip('Call'),findsOneWidget);
        expect(tester.takeException(),isNull);
      }
    });
  }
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


