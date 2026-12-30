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
    final owners = {
      for (final row in team.activeRows) row['id']: row['_owner'],
    };
    final byOwner = <dynamic,List<Task>>{};
    for(final t in all) {
      (byOwner[owners[t.id]] ??= <Task>[]).add(t);
    }
    final staff = List<Data>.from(team.state['users'] ?? []);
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
        box(context, [
          Text('Team performance', style: type(17, weight: FontWeight.bold)),
          const Text('Jobs won / assigned enquiries'),
          for (final u in staff)
            Builder(
              builder: (_) {
                bool own(Task t) => owners[t.id] == u['id'];
                final list = byOwner[u['id']] ?? <Task>[];
                final wins = list.where(wonWork).length;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(u['name']),
                  trailing: Text('$wins / ${list.length}'),
                  subtitle: LinearProgressIndicator(
                    value: list.isEmpty ? 0 : wins / list.length,
                    color: teal,
                    backgroundColor: line,
                  ),
                  onTap: () => show(u['name'], own),
                );
              },
            ),
          if (staff.isEmpty) const Text('No team members to show'),
        ]),
        const SizedBox(height: 12),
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
