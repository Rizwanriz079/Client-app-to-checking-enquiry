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
  int span = 0;
  @override
  Widget build(BuildContext context) {
    final team = widget.team, range = widget.period;
    final all = reportLeads(team, range);
    final won = all.where(wonWork).length,
        rate = all.isEmpty ? 0.0 : won / all.length;
    final owners = {
      for (final row in team.activeRows) row['id']: row['_owner'],
    };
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
                final list = all.where(own).toList();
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
          for (final h in Heat.values)
            meter(h.label, (t) => t.heat == h, priority(h)),
          meter('Unrated', (t) => t.heat == null, muted),
        ]),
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
          Builder(
            builder: (_) {
              final end = range?.end ?? DateTime.now();
              DateTime start(int n) => span == 2
                  ? DateTime(end.year, end.month - n)
                  : DateTime(
                      end.year,
                      end.month,
                      end.day - (span == 1 ? end.weekday - 1 + 7 * n : n),
                    );
              return Column(
                children: [
                  for (int j = 4; j >= 0; j--)
                    Builder(
                      builder: (_) {
                        final low = start(j), high = start(j - 1);
                        return meter(
                          span == 2
                              ? '${months[low.month - 1]} ${low.year}'
                              : span == 1
                              ? 'Week of ${brief(low)}'
                              : brief(low),
                          (t) {
                            final d = t.enquiryDate?.toLocal();
                            return d != null &&
                                !d.isBefore(low) &&
                                d.isBefore(high);
                          },
                          teal,
                        );
                      },
                    ),
                ],
              );
            },
          ),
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
