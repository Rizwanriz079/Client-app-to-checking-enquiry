import 'package:flutter/foundation.dart' show ValueKey;
import 'package:flutter/services.dart' show TextEditingValue;
import 'package:material_ui/material_ui.dart' show TextEditingController, MaterialApp, Scaffold, SingleChildScrollView;
import 'package:ridge/alerts.dart';
import 'dart:ui' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ridge/tasks.dart';
import 'package:ridge/lead_rules.dart';
import 'package:ridge/main.dart';

void main() {
  test('One call, then a stage change, keeps the same enquiry', () {
    final now = DateTime(2027, 1, 2, 0, 5);
    final lead = Task(1, 'Customer', 'Town', Activity.enquiry, now, true, []);
    final logged = lead.update(Activity.enquiry, now, edit: true,
        contacted: true, note: 'Meeting tomorrow');
    final later = now.add(const Duration(seconds: 30));
    for (final note in ['', 'Meeting tomorrow']) {
      final retry = logged.update(Activity.enquiry, later, edit: true,
          contacted: true, note: note);
      expect(retry.history, logged.history);
      expect(retry.followed, now);
    }
    final next = logged.update(Activity.interested, later, edit: true);
    expect(next.id, lead.id);
    expect(next.followed, now);
    expect(next.history.length, 2);
    expect(next.history.first, endsWith('Interested'));
    expect(next.history.last, contains('Meeting tomorrow'));
    expect(next.update(Activity.interested, later, edit: true).history, next.history);
    expect(next.update(Activity.confirmed, later, edit: true).job, isTrue);
    expect(next.update(Activity.rejected, later, edit: true).open, isFalse);
    expect(logged.update(Activity.enquiry, later, edit: true,
        contacted: true, note: 'Different note').history.length, 2);
  });

  testWidgets('Changing the stage without logging a second call', (tester) async {
    final now = DateTime.now();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Editor(id: 1,
      task: Task(1, 'Customer', 'Town', Activity.enquiry,
        now.add(const Duration(days: 1)), true, [], phone: '9876543210', followed: now)))));
    expect(find.textContaining('Last follow-up'), findsOneWidget);
    final choice = find.byKey(const ValueKey('stage-interested'));
    await tester.ensureVisible(choice);
    await tester.tap(choice);
    await tester.pumpAndSettle();
    expect(find.text('Save · Interested'), findsOneWidget);
    expect(find.text('Followed up · schedule next'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test("Sales amounts are independent of report and finance permissions",(){
    final team=Team("");
    for(final role in ["Manager","Employee","Admin","Sales"]){
      team.state={"role":role,"rights":["view","finance","team","employee_report"]};
      expect(team.salesValues,isFalse);
      team.state["rights"]=["view","sales_values"];
      expect(team.salesValues,isTrue);
      expect(team.employeeReport,isFalse);
      expect(encodeStaff(team.state)["rights"],contains("sales_values"));
    }
  });
  testWidgets("Personal dashboard hides locked totals even with cached amounts",(tester)async{
    final row=<String,dynamic>{"assigned":5,"wins":2,"pending":2,"lost":1,"entered":4,"quoted":1,"attended":3,"amount":14500,"missing":0};
    for(final unlocked in [false,true]){
      await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:PersonalSales(row,showMoney:unlocked)))));
      expect(find.text("2 sales won"),findsOneWidget);
      expect(find.textContaining("40.0%"),findsOneWidget);
      expect(find.textContaining("Agreed sales"),unlocked?findsOneWidget:findsNothing);
      expect(find.textContaining("₹"),unlocked?findsOneWidget:findsNothing);
    }
  });
  test("Only owner or explicitly authorised Admin sees staff sales",(){
    final team=Team("");
    for(final role in ["Super Admin","Manager","Employee","Admin","Sales"]){
      team.state={"role":role,"rights":["view","team"]};
      expect(team.employeeReport,role=="Super Admin");
      team.state["rights"]=["view","employee_report"];
      expect(team.employeeReport,role=="Super Admin"||role=="Admin");
      if(role!="Super Admin") expect(encodeStaff(team.state)["rights"].contains("employee_report"),role=="Admin");
    }
  });
  test('Phone entries accept only ten digits on save', () {
    String edit(String old, String typed) => phoneInputs.single.formatEditUpdate(
        TextEditingValue(text: old), TextEditingValue(text: typed)).text;
    const phone = '9876543210';
    expect(tenDigits(phone), isTrue);
    for (final v in ['', '987654321', '98765432100', '987654321a']) {
      expect(tenDigits(v), isFalse);
    }
    expect(edit('', phone), phone);
    expect(edit(phone, '${phone}1'), phone);
    expect(edit('98', '98x'), '98');
    expect(edit('', '+91 98765-43210'), phone);
    expect(edit('', '12345678901'), '');
    expect(edit(phone, '987654321'), '987654321');
    final c = TextEditingController();
    fillSpoken('phone 98765 43210', {'phone': c});
    expect(c.text, phone);
    fillSpoken('phone 98765432100', {'phone': c});
    expect(c.text, isEmpty);
    c.dispose();
  });
  test('Numeric fields reject malformed amounts and email codes', () {
    expect(validDecimal('100.25'), isTrue);
    for (final v in ['1.2.3','-20','1.009','NaN','1e8','']) {
      expect(validDecimal(v), isFalse);
    }
    expect(validMailCode('012345'), isTrue);
    expect(validMailCode('12345x'), isFalse);
    expect(validMailCode('12345'), isFalse);
  });
  test('Sound choices persist and have separate channels',(){
    expect(Rules().tone, AlertTone.chime);
    expect(Rules({'tone':'invalid'}).tone, AlertTone.chime);
    expect(AlertTone.values.map((t)=>t.channel).toSet().length,3);
    for(final tone in AlertTone.values){
      final rules=Rules({'tone':tone.name});
      expect(Rules(rules.values).tone,tone);
      expect(Reminders.details(tone,true).android!.channelId,tone.channel);
    }
  });
  testWidgets('Changing appearance keeps the open Settings route and agenda', (tester) async {
    await tester.pumpWidget(const RidgeApp(preview: []));
    await tester.pump();
    final before=tester.state(find.byType(Agenda));
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Advanced'), findsNothing);
    final change=selectLook(tester.element(find.text('Settings').first));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Black & White'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Black & White'));
    await tester.pumpAndSettle();
    await change;
    await tester.pumpAndSettle();
    expect(lookOf(tester.element(find.text('Settings').first)),Look.mono);
    expect(tester.state(find.byType(Agenda,skipOffstage:false)),same(before));
    await tester.pumpWidget(const RidgeApp(preview: []));
  });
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




