part of 'main.dart';

class AshMark extends StatelessWidget {
  final double size;
  const AshMark(this.size, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: const Color(0xff033836),
      borderRadius: BorderRadius.circular(size * .24),
    ),
    child: CustomPaint(painter: const _RoofMark(false)),
  );
}

class AshSplash extends StatefulWidget {
  const AshSplash({super.key});
  @override
  State<AshSplash> createState() => _AshSplashState();
}

class _AshSplashState extends State<AshSplash> {
  bool ready = false;
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1450), () {
      if (mounted) setState(() => ready = true);
    });
  }

  @override
  Widget build(BuildContext context) => ready
      ? const Setup()
      : const Scaffold(
          backgroundColor: Color(0xff033836),
          body: SafeArea(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AshMark(185),
                    Text(
                      'Ashcrest',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 46,
                        letterSpacing: -1.8,
                        color: Color(0xfffffbef),
                      ),
                    ),
                    Text(
                      'ROOFINGS',
                      style: TextStyle(
                        fontSize: 17,
                        letterSpacing: 6,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 64),
                    SizedBox(
                      width: 100,
                      child: LinearProgressIndicator(
                        color: Color(0xffef681a),
                        backgroundColor: Color(0xff295955),
                        minHeight: 3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
}

bool wonWork(Task t) => t.job || t.stage == Activity.done;
typedef LeadFilter = bool Function(Task);

class CompanyReport extends StatefulWidget {
  final Team team;
  final Future<void> Function(Task) open;
  final ValueChanged<DateTimeRange?> periodChanged;
  final DateTimeRange? period;
  const CompanyReport(
    this.team,
    this.open,
    this.periodChanged,
    this.period, {
    super.key,
  });
  @override
  State<CompanyReport> createState() => _CompanyReportState();
}

class _CompanyReportState extends State<CompanyReport> {
  int span = 1;
  @override
  Widget build(BuildContext context) {
    final team = widget.team, range = widget.period;
    final all = reportLeads(team, range);
    final won = all.where(wonWork).length,
        rate = all.isEmpty ? 0.0 : won / all.length;
    final ownerMap = {for(final r in team.activeRows) r['id']:r['_owner']};
    final cloud = team is CloudTeam ? team : null;
    Future<void> show(String title, LeadFilter matches) async {
      final selected = await Navigator.push<Task>(
        context,
        MaterialPageRoute(
          builder: (ctx) {
            final rows = all.where(matches).toList();
            return Scaffold(
              appBar: AppBar(title: Text(title)),
              body: SafeArea(
                child: rows.isEmpty
                    ? const Center(child: Text('No matching enquiries'))
                    : ListView.builder(
                        itemCount: rows.length,
                        itemBuilder: (_, i) {
                          final t = rows[i];
                          return ListTile(
                            title: Text(t.name),
                            subtitle: Text(
                              [
                                t.stage.label,
                                t.location,
                              ].where((v) => v.isNotEmpty).join(' · '),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.pop(ctx, t),
                          );
                        },
                      ),
              ),
            );
          },
        ),
      );
      if (selected != null && mounted) await widget.open(selected);
    }

    Widget meter(String name, LeadFilter f, Color color) {
      final n = all.where(f).length;
      return InkWell(
        onTap: () => show(name, f),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: Text(name, style: type(14))),
                  Text('$n', style: type(14, weight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: all.isEmpty ? 0 : n / all.length,
                minHeight: 7,
                color: color,
                backgroundColor: line,
                borderRadius: BorderRadius.circular(6),
              ),
            ],
          ),
        ),
      );
    }

    final stats = <(String, LeadFilter)>[
      if (cloud?.quotes != false)
        ('Quote sent', (t) => t.stage == Activity.quoted),
      ('Active works', (t) => t.job),
      ('Completed', (t) => t.stage == Activity.done),
      ('Lost', (t) => t.stage == Activity.rejected),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(team.brand, style: type(18, weight: FontWeight.bold)),
        Wrap(
          spacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton.icon(
              icon: const Icon(Icons.date_range),
              label: Text(
                range == null
                    ? 'All enquiry dates'
                    : '${fullDay(range.start)} – ${fullDay(range.end)}',
              ),
              onPressed: () async {
                final d = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2000),
                  lastDate: DateTime.now(),
                  initialDateRange: range,
                );
                if (d != null && mounted) widget.periodChanged(d);
              },
            ),
            if (range != null)
              TextButton(
                onPressed: () => widget.periodChanged(null),
                child: const Text('Clear'),
              ),
          ],
        ),
        Container(
          decoration: panel(color: const Color(0xff033836), radius: 20),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Jobs won', style: type(15, color: Colors.white)),
              InkWell(
                onTap: () => show('Jobs won', wonWork),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$won',
                        style: type(
                          36,
                          color: Colors.white,
                          weight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: Colors.white),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: rate,
                minHeight: 7,
                color: const Color(0xffff7828),
                backgroundColor: Colors.white24,
                borderRadius: BorderRadius.circular(8),
              ),
              TextButton(
                onPressed: () => show('All enquiries', (_) => true),
                child: Text(
                  '${all.length} enquiries   ·   ${(rate * 100).round()}% conversion',
                  style: type(14, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        box(context, [
          Text('Enquiry trends', style: type(17, weight: FontWeight.bold)),
          const Text('Enquiries by date received'),
          Wrap(
            spacing: 8,
            children: [
              for (final (i, name) in ['Daily', 'Weekly', 'Monthly'].indexed)
                ChoiceChip(
                  label: Text(name),
                  selected: i == span,
                  onSelected: (_) => setState(() => span = i),
                ),
            ],
          ),
          Builder(builder: (_) {
            final end = range?.end ?? DateTime.now();
            final bins = trendBins(all,end,span);
            final peak = bins.fold<int>(1,(n,b)=>b.total>n ? b.total : n);
            return Column(children:[
              const SizedBox(height:14),
              Row(children:[tag('Enquiries',teal),const SizedBox(width:8),tag('Jobs won',const Color(0xffa64c10))]),
              const SizedBox(height:12),
              Row(crossAxisAlignment:CrossAxisAlignment.end,children:[
                for(final b in bins)
                  Expanded(child:InkWell(
                    onTap:()=>show(fullDay(b.start), (t)=>b.contains(t.enquiryDate)),
                    child:Column(children:[
                      FittedBox(child:Text('${b.total}',style:type(13,weight:FontWeight.bold))),
                      const SizedBox(height:4),
                      SizedBox(height:106,child:Align(alignment:Alignment.bottomCenter,
                        child:Container(width:24,height:106*b.total/peak,
                          decoration:panel(color:teal,radius:5),
                          alignment:Alignment.bottomCenter,
                          child:Container(height:106*b.won/peak,decoration:panel(color:const Color(0xfffa9146),radius:5))))),
                      const SizedBox(height:6),
                      FittedBox(child:Text(span==2 ? months[b.start.month-1] : brief(b.start),style:type(12,color:muted))),
                      Text('${b.won}',style:type(12,color:const Color(0xffa64c10))),
                    ]),
                  )),
              ]),
              const SizedBox(height:12),
              Text('Tap a period to see its enquiries and current outcomes.',style:type(12,color:muted)),
            ]);
          }),
        ]),
        const SizedBox(height:14),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          mainAxisExtent: 86,
          children: [
            for (final s in stats)
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: () => show(s.$1, s.$2),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: FittedBox(
                      alignment: Alignment.centerLeft,
                      fit: BoxFit.scaleDown,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${all.where(s.$2).length}',
                            style: type(24, weight: FontWeight.w700),
                          ),
                          Text(s.$1, style: type(14, color: muted)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (cloud != null && cloud.employeeReport)
          EmployeeReport(cloud, range, key:ObjectKey(cloud.state),
            inspect:(u) => show(u['name'], (task)=>ownerMap[task.id]==u['id'])),
        box(context, [
          Text('Sales pipeline', style: type(17, weight: FontWeight.bold)),
          const Text('Current stage of each enquiry'),
          for (final a in Activity.values)
            if ((a != Activity.quoted || cloud?.quotes != false) &&
                (a != Activity.quality || cloud?.quality != false))
              meter(
                a.label,
                (t) => t.stage == a,
                a == Activity.rejected ? red : teal,
              ),
        ]),
        const SizedBox(height: 12),
        box(context, [
          Text('Lead priority', style: type(17, weight: FontWeight.bold)),
          Center(child: SizedBox.square(dimension:142,child:CustomPaint(
            painter:PriorityRing([for(final h in [...Heat.values,null]) all.where((t)=>t.heat==h).length]),
            child:Center(child:Text('${all.length}',style:type(22,weight:FontWeight.bold)))))),
          for (final h in Heat.values)
            meter(h.label, (t) => t.heat == h, priority(h)),
          meter('Unrated', (t) => t.heat == null, muted),
        ]),
        LeadCategoryReport(all),
      ],
    );
  }
}

List<Task> reportLeads(Team team, DateTimeRange? range) => team.leads
    .where((t) => range == null || inPeriod(t.enquiryDate, range))
    .toList();

class RecyclePage extends StatefulWidget {
  final Team team;
  const RecyclePage(this.team, {super.key});
  @override
  State<RecyclePage> createState() => _RecyclePageState();
}

class _RecyclePageState extends State<RecyclePage> {
  bool busy = false;
  Future<void> change(Data r, bool purge) async {
    if (busy) return;
    if (purge &&
        await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: Text("Permanently delete ${r['name']}?"),
                content: const Text('This cannot be undone.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text(
                      'Delete permanently',
                      style: TextStyle(color: red),
                    ),
                  ),
                ],
              ),
            ) !=
            true)
      return;
    if (!mounted) return;
    setState(() => busy = true);
    try {
      await widget.team.recover(r, purge);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update. Refresh and try again.'),
          ),
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.team.archivedRows;
    return Scaffold(
      appBar: AppBar(title: const Text('Deleted records')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (busy) const LinearProgressIndicator(),
            if (rows.isEmpty) const Center(child: Text('No deleted records')),
            for (final r in rows)
              Card(
                child: ExpansionTile(
                  title: Text(r['name']),
                  subtitle: Text(
                    "Deleted by ${r['extras']['removedBy']} · ${DateTime.tryParse(r['extras']['removedAt'])?.toLocal().toString().split('.').first ?? ''}",
                  ),
                  children: [
                    Text(Task.read(r).stage.label),
                    FilledButton(
                      onPressed: busy ? null : () => change(r, false),
                      child: const Text('Restore enquiry'),
                    ),
                    TextButton(
                      onPressed: busy ? null : () => change(r, true),
                      child: const Text(
                        'Delete permanently',
                        style: TextStyle(color: red),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> jsonView(BuildContext context, Data data, bool export) async {
  final rows = List<Data>.from(data['tasks'] ?? []);
  final text = const JsonEncoder.withIndent('  ').convert(data);
  bool raw = false;
  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => StatefulBuilder(
        builder: (ctx, set) => Scaffold(
          appBar: AppBar(
            title: Text(export ? 'Export preview' : 'Import preview'),
          ),
          body: SafeArea(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Show JSON'),
                  subtitle: Text('${rows.length} records'),
                  value: raw,
                  onChanged: (v) => set(() => raw = v),
                ),
                Expanded(
                  child: raw
                      ? SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: SelectableText(
                            text,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                            ),
                          ),
                        )
                      : ListView.builder(
                          itemCount: rows.length,
                          itemBuilder: (_, i) {
                            final r = rows[i];
                            return ExpansionTile(
                              title: Text('${r["name"] ?? "Unnamed"}'),
                              subtitle: Text(
                                '${r["stage"] ?? ""} · ${r["site"] ?? ""}',
                              ),
                              children: [
                                for (final e in r.entries)
                                  ListTile(
                                    title: Text(e.key),
                                    subtitle: Text('${e.value ?? "—"}'),
                                  ),
                              ],
                            );
                          },
                        ),
                ),
                if (export)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: FilledButton(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: text));
                        if (ctx.mounted)
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'JSON copied. Clear your clipboard after use.',
                              ),
                            ),
                          );
                      },
                      child: const Text('Copy JSON'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}


class TrendBin {
  final DateTime start,end;
  int total=0,won=0;
  TrendBin(this.start,this.end);
  bool contains(DateTime? value){
    final d=value?.toLocal();
    return d!=null && !d.isBefore(start) && d.isBefore(end);
  }
}
List<TrendBin> trendBins(List<Task> tasks,DateTime end,int span){
  DateTime start(int n)=>span==2 ? DateTime(end.year,end.month-n) :
    DateTime(end.year,end.month,end.day-(span==1 ? end.weekday-1+7*n : n));
  final bins=[for(int n=5;n>=0;n--) TrendBin(start(n),n==0 ? DateTime(end.year,end.month,end.day+1) : start(n-1))];
  for(final task in tasks){
    final date=task.enquiryDate;
    for(final bin in bins){
      if(!bin.contains(date)) continue;
      bin.total++;
      if(wonWork(task)) bin.won++;
      break;
    }
  }
  return bins;
}
class PriorityRing extends CustomPainter {
  final List<int> counts;
  PriorityRing(this.counts);
  @override
  void paint(Canvas c,Size size){
    final rect=(Offset.zero & size).deflate(14);
    final brush=Paint()..style=PaintingStyle.stroke..strokeWidth=15..color=line;
    c.drawOval(rect,brush);
    final total=counts.fold<int>(0,(a,b)=>a+b);
    if(total==0)return;
    final colors=[for(final h in Heat.values) priority(h),muted];
    double angle=-1.570796327;
    for(int i=0;i<counts.length;i++){
      final sweep=6.283185307*counts[i]/total;
      if(sweep>0)c.drawArc(rect,angle,sweep,false,brush..color=colors[i]);
      angle+=sweep;
    }
  }
  @override
  bool shouldRepaint(PriorityRing old)=>old.counts!=counts;
}


class EmployeeReport extends StatefulWidget {
  final CloudTeam team;
  final DateTimeRange? period;
  final ValueChanged<DateTimeRange?>? change;
  final ValueChanged<Data>? inspect;
  final bool personal;
  const EmployeeReport(this.team,this.period,{super.key,this.personal=false,this.change,this.inspect});
  @override
  State<EmployeeReport> createState()=>_EmployeeReportState();
}

class _EmployeeReportState extends State<EmployeeReport> {
  String search='';
  bool get allowed => widget.personal ? widget.team.can('view') : widget.team.employeeReport;
  late Future<List<Data>> request=fetch();
  Future<List<Data>> fetch() async {
    if(!allowed) return [];
    final range=widget.period;
    return List<Data>.from(await widget.team.db.rpc('ridge_sales_dashboard',params:{
      'personal':widget.personal,
      'date_from':range?.start.toIso8601String().substring(0,10),
      'date_to':range?.end.toIso8601String().substring(0,10),
    }));
  }
  @override
  void didUpdateWidget(EmployeeReport old){
    super.didUpdateWidget(old);
    if(old.period!=widget.period) request=fetch();
  }
  @override
  Widget build(BuildContext context){
    if(!allowed)return const SizedBox.shrink();
    final range=widget.period;
    final primary=Theme.of(context).colorScheme.primary;
    Widget metric(String label,String value)=>Padding(
      padding:const EdgeInsets.symmetric(vertical:5),
      child:Row(children:[Expanded(child:Text(label,style:type(14,color:muted))),
        Flexible(child:Text(value,style:type(15,weight:FontWeight.bold)))]));
    return Padding(padding:const EdgeInsets.only(bottom:14),child:box(context,[
      Row(children:[
        Expanded(child:Text(widget.personal?'My performance':'Employee performance', style:type(18,weight:FontWeight.bold))),
        IconButton(tooltip:'Refresh employee report',onPressed:()=>setState(()=>request=fetch()),icon:const Icon(Icons.refresh)),
      ]),
      if(widget.change!=null) Wrap(children:[
        TextButton.icon(icon:const Icon(Icons.date_range),
          label:Text(range==null?'All enquiry dates':'${fullDay(range.start)} – ${fullDay(range.end)}'),
          onPressed:()async{
            final d=await showDateRangePicker(context:context,firstDate:DateTime(2000),lastDate:DateTime.now(),initialDateRange:range);
            if(mounted && d!=null)widget.change!(d);
          }),
        if(range!=null)TextButton(onPressed:()=>widget.change!(null),child:const Text('Clear')),
      ]),
      FutureBuilder<List<Data>>(future:request,builder:(context,snapshot){
        if(snapshot.connectionState!=ConnectionState.done)return const LinearProgressIndicator();
        if(snapshot.hasError)return const Text('Report unavailable. Check your access and refresh.');
        final rows=snapshot.data!;
        final money=widget.team.salesValues && rows.isNotEmpty && rows.every((r)=>r['amount'] is num);
        if(widget.personal){
          if(rows.length!=1 || rows.first['id']!=widget.team.state['uid'])return const Text('Refresh your dashboard.');
          return PersonalSales(rows.first,showMoney:money);
        }
        final total=money?rows.fold<double>(0,(v,r)=>v+(r['amount'] as num)):0.0;
        int count(String k)=>rows.fold<int>(0,(v,r)=>v+(r[k] as int));
        return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          if(money)Text("Agreed sales · ${rupees(total)}",style:type(25,color:primary,weight:FontWeight.bold)),
          Text(' ${count("wins")} won from ${count("assigned")} enquiries'),
          if(money && count('missing')>0)Text('${count("missing")} won without an agreed value'),
          const SizedBox(height:12),
          TextField(decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Employee or department',isDense:true),
            onChanged:(s)=>setState(()=>search=s.trim().toLowerCase())),
          for(final r in rows)
            if("${r['name']} ${r['department']??''}".toLowerCase().contains(search))
              Builder(builder:(_){
                final int assigned=r['assigned'],wins=r['wins'];
                final rate=assigned==0?0.0:wins/assigned;
                return ExpansionTile(
                  key:ValueKey(r['id']),tilePadding:EdgeInsets.zero,
                  title:Text(!money?r["name"]:"${r['name']} · ${rupees((r['amount'] as num).toDouble())}",style:type(16,weight:FontWeight.bold)),
                  subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                    Text('$wins / $assigned won · ${r["attended"]} attended',style:type(13,color:muted)),
                    const SizedBox(height:6),
                    LinearProgressIndicator(value:rate,minHeight:5,color:primary,backgroundColor:line),
                  ]),
                  children:[
                    if((r['department']??'')!='')metric('Department',r['department']),
                    metric('Enquiries entered','${r["entered"]}'),
                    metric('Assigned enquiries','$assigned'),
                    metric('Pending enquiries','${r["pending"]}'),
                    metric('Customers attended','${r["attended"]}'),
                    metric('At quotation stage','${r["quoted"]}'),
                    metric('Rejected','${r["lost"]}'),
                    metric('Sales won','$wins'),
                    metric('Conversion',assigned==0?'—':'${(rate*100).toStringAsFixed(1)}%'),
                    if(money)metric('Agreed sales',rupees((r['amount'] as num).toDouble())),
                    if(money && r['missing']>0)metric('Missing value','${r["missing"]}'),
                    if(widget.inspect!=null)TextButton(onPressed:()=>widget.inspect!(r),child:const Text('View assigned enquiries')),
                  ]);
              }),
          const SizedBox(height:8),
          Text('Filtered by enquiry date. Sales count confirmed and later work under its current owner. Entry and contact tracking starts with this update. Each employee counts a phone number once.',style:type(12,color:muted)),
        ]);
      }),
    ]));
  }
}

class PersonalSales extends StatelessWidget {
  final Data row;
  final bool showMoney;
  const PersonalSales(this.row,{required this.showMoney,super.key});

  @override
  Widget build(BuildContext context){
    final int assigned=row['assigned'], wins=row['wins'];
    final ratio=assigned==0?0.0:wins/assigned;
    final primary=Theme.of(context).colorScheme.primary;
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Container(
        decoration:panel(color:primary,radius:16),
        padding:const EdgeInsets.all(16),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('$wins sales won',style:type(23,color:Colors.white,weight:FontWeight.bold)),
          Text(assigned==0?'No assigned enquiries':'$assigned assigned · ${(ratio*100).toStringAsFixed(1)}% conversion',style:type(14,color:Colors.white)),
          const SizedBox(height:10),
          LinearProgressIndicator(value:ratio,color:Colors.white,backgroundColor:Colors.white30,minHeight:6),
          if(showMoney && row['amount'] is num)...[
            const SizedBox(height:12),
            Text('Agreed sales · ${rupees((row["amount"] as num).toDouble())}',style:type(16,color:Colors.white)),
            if(row['missing']>0)Text('${row["missing"]} sales without an amount',style:type(13,color:Colors.white)),
          ],
        ])),
      const SizedBox(height:12),
      LayoutBuilder(builder:(_,b){
        final width=b.maxWidth;
        final columns=width>=600?3:width>=250?2:1;
        return Wrap(spacing:10,runSpacing:10,children:[
          for(final item in const [
            ('entered','Added by me'),('pending','Pending enquiries'),
            ('attended','Customers attended'),('quoted','At quotation stage'),
            ('lost','Rejected'),('assigned','Assigned to me'),
          ])
            Container(width:(width-10*(columns-1))/columns,
              decoration:panel(color:Theme.of(context).colorScheme.surfaceContainerLow,radius:12),
              padding:const EdgeInsets.all(12),
              child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text('${row[item.$1]}',style:type(21,weight:FontWeight.bold)),
                Text(item.$2,style:type(13,color:muted)),
              ]))
        ]);
      }),
      const SizedBox(height:10),
      Text('By enquiry date. Added and attended count your activity. Pending and won count your current assignments.',style:type(12,color:muted)),
    ]);
  }
}
