part of 'main.dart';

bool inPeriod(DateTime? value, DateTimeRange range) {
  if (value == null) return false;
  final date = DateUtils.dateOnly(value.toLocal());
  return !date.isBefore(DateUtils.dateOnly(range.start)) &&
      !date.isAfter(DateUtils.dateOnly(range.end));
}

String fullDay(DateTime d) => '${brief(d)} ${d.year}';
String durationLabel(int minutes) => minutes % 1440 == 0
    ? '${minutes ~/ 1440} d'
    : minutes % 60 == 0
    ? '${minutes ~/ 60} h'
    : '$minutes min';

class Rules {
  final Map<String, dynamic> values;
  Rules([Map<String, dynamic>? prefs])
    : values = {
        'popup': true,
        'tomorrow': true,
        'hour': 18,
        'hot': 30,
        'warm': 240,
        'cold': 4320,
        'quoted': 1440,
        'missed': 120,
        ...?prefs,
      };
  int get hour => values['hour'];
  int get quoteHours => values['quoted'] ~/ 60;
  int delay(Activity stage, Heat? heat) {
    if (stage == Activity.enquiry && heat != null) return values[heat.name];
    return values[stage.name] ?? stage.hours * 60;
  }
}

extension _Preferences on _AgendaState {
  Future<void> settings() async {
    final draft = Rules(rules.values);
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, update) {
            Widget toggle(String key, String title) => SwitchListTile(
              title: Text(title, style: type(15)),
              value: draft.values[key],
              onChanged: (v) => update(() => draft.values[key] = v),
            );
            Widget choice(String key, String label, List<int> options) =>
                ListTile(
                  title: Text(label, style: type(15)),
                  trailing: DropdownButton<int>(
                    value: draft.values[key],
                    items: [
                      for (final v in options)
                        DropdownMenuItem(
                          value: v,
                          child: Text(
                            key == 'hour'
                                ? (v == 0
                                      ? 'Off'
                                      : clockText(DateTime(2026, 1, 1, v)))
                                : durationLabel(v),
                            style: type(14),
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) update(() => draft.values[key] = v);
                    },
                  ),
                );
            return Scaffold(
              appBar: AppBar(centerTitle: false, title: const Text('Settings')),
              body: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                      children: [
                        if (widget.team != null)
                          box(ctx, [
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  const AshMark(42),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          widget.team!.state['name'],
                                          style: type(
                                            18,
                                            weight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          widget.team!.brand,
                                          style: type(14, color: muted),
                                        ),
                                        const SizedBox(height: 6),
                                        Wrap(
                                          spacing: 10,
                                          runSpacing: 4,
                                          children: [
                                            Text(
                                              staffTitle(widget.team!.state),
                                              style: type(14, color: teal),
                                            ),
                                            Text(
                                              syncStatus,
                                              style: type(13, color: muted),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!widget.team!.admin) ...[
                              const Divider(height: 1),
                              ExpansionTile(
                                leading: const Icon(Icons.shield_outlined),
                                title: const Text('My permissions'),
                                subtitle: Text(
                                  widget.team!.state['department'] ?? 'Team',
                                ),
                                children: [
                                  for (final item in grants.entries)
                                    if (widget.team!.can(item.key))
                                      ListTile(
                                        dense: true,
                                        leading: const Icon(
                                          Icons.check,
                                          color: teal,
                                        ),
                                        title: Text(item.value),
                                      ),
                                ],
                              ),
                            ],
                            if (!widget.team!.admin && widget.team!.canAddStaff)
                              ListTile(
                                leading: const Icon(Icons.person_add_alt),
                                title: const Text('Add employee'),
                                subtitle: Text(widget.team!.state['department']),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () async {
                                  await Navigator.push<void>(ctx, MaterialPageRoute(
                                    builder: (_) => TeamSetup(team: widget.team!),
                                  ));
                                  if (mounted) await refresh();
                                },
                              ),
                            if (widget.team!.can('export') ||
                                (widget.team!.can('import') &&
                                    widget.team!.can('create')))
                              ListTile(
                                leading: const Icon(Icons.storage_outlined),
                                title: const Text('Data tools'),
                                subtitle: const Text('JSON preview & transfer'),
                                onTap: () async {
                                  await Navigator.push(
                                    ctx,
                                    MaterialPageRoute(
                                      builder: (_) => Accounts(
                                        session: widget.team,
                                        start: 'data',
                                      ),
                                    ),
                                  );
                                  if (mounted) {
                                    tasks = widget.team!.leads;
                                    redraw();
                                    await refresh();
                                  }
                                },
                              ),
                            if (cloud?.can('view') == true)
                              ListTile(
                                leading: const Icon(Icons.roofing),
                                title: const Text('Roofing catalogue'),
                                subtitle: Text(
                                  cloud!.manageProducts
                                      ? 'Add products and manage rates'
                                      : 'View products',
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => Navigator.push(
                                  ctx,
                                  MaterialPageRoute(
                                    builder: (_) => Accounts(
                                      session: cloud,
                                      start: 'catalogue',
                                    ),
                                  ),
                                ),
                              ),
                          ], pad: 0),
                        box(ctx, [
                          ListTile(
                            title: const Text('Lead layout'),
                            subtitle: const Text('On this device'),
                            trailing: layoutPicker(cardLayout ?? (MediaQuery.sizeOf(ctx).width < 980), (v) {
                              changeLayout(v);
                              update(() {});
                            }),
                          ),
                        ],pad: 0),
                        if (widget.team?.admin == true)
                          AdminTools(widget.team!, () {
                            if (mounted) {
                              tasks = widget.team!.leads;
                              if (cloud?.quotes == false && tab == 3) tab = 1;
                              redraw();
                            }
                            if (ctx.mounted) update(() {});
                          }),
                        if (widget.team?.admin == true) ...[
                          const SizedBox(height: 16),
                          box(ctx, [
                            ListTile(
                              leading: const Icon(Icons.palette_outlined),
                              title: const Text('Appearance'),
                              subtitle: Text(lookOf(ctx).label),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => selectLook(ctx),
                            ),
                            if (!kIsWeb) ...[
                              const Divider(height: 1, indent: 56),
                              ListTile(
                                leading: const Icon(Icons.apps),
                                title: const Text('App icon'),
                                subtitle: const Text('Home screen style'),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => chooseLauncher(ctx),
                              ),
                            ],
                          ], pad: 0),
                        ],
                        const SizedBox(height: 20),
                        Text('Reminders', style: heading),
                        const SizedBox(height: 12),
                        Material(
                          borderRadius: BorderRadius.circular(16),
                          color: Colors.white,
                          child: Column(
                            children: [
                              toggle('popup', 'Daily popup'),
                              toggle('tomorrow', 'Show tomorrow in popup'),
                              choice('hour', 'Evening check', [
                                0,
                                16,
                                17,
                                18,
                                19,
                                20,
                                21,
                              ]),
                              if (!kIsWeb)
                                ListTile(
                                  leading: const Icon(Icons.volume_up_outlined),
                                  title: const Text('Test reminder sound'),
                                  onTap: () => refresh(ask: true, test: true),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        Text('Expected work start', style: heading),
                        const LeadWindows(),
                        Text('Follow-up reminders', style: heading),
                        const SizedBox(height: 6),
                        Text(
                          'Used for new enquiries and activity changes. Dates you set yourself stay unchanged.',
                          style: type(13, color: muted),
                        ),
                        const SizedBox(height: 12),
                        Material(
                          borderRadius: BorderRadius.circular(16),
                          color: Colors.white,
                          child: Column(
                            children: [
                              for (final h in Heat.values)
                                choice(h.name, '${h.label} callback', [
                                  15,
                                  30,
                                  60,
                                  120,
                                  240,
                                  300,
                                  780,
                                  1440,
                                  2160,
                                  2880,
                                  4320,
                                  10080,
                                ]),
                              choice('missed', 'No answer', [
                                30,
                                60,
                                120,
                                240,
                                300,
                                1440,
                              ]),
                              if (cloud?.quotes != false)
                                choice('quoted', 'Quote sent', [
                                  60,
                                  240,
                                  300,
                                  780,
                                  1440,
                                  2160,
                                  2880,
                                  4320,
                                  10080,
                                ]),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () async {
                            try {
                              await applyRules(draft);
                              if (ctx.mounted) Navigator.pop(ctx);
                            } catch (_) {
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Could not save reminder settings.',
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                          child: const Text('Save reminders'),
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: Text(
                            'Ashcrest Roofings 1.14.2',
                            style: type(12, color: muted),
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (widget.team != null)
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                            ),
                            onPressed: () async {
                              final confirmed = await showDialog<bool>(
                                context: ctx,
                                builder: (d) => AlertDialog(
                                  title: const Text('Sign out?'),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(d, false),
                                      child: const Text('Cancel'),
                                    ),
                                    FilledButton(
                                      onPressed: () => Navigator.pop(d, true),
                                      child: const Text('Sign out'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed != true || !ctx.mounted) return;
                              try {
                                await widget.team!.call('logout');
                              } finally {
                                if (ctx.mounted) returnToLogin(ctx);
                              }
                            },
                            icon: const Icon(Icons.logout),
                            label: const Text('Sign out'),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> chooseDates() async {
    var due = byReminder;
    final today = DateUtils.dateOnly(DateTime.now());
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Filter leads', style: heading),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final v in [false, true])
                      ChoiceChip(
                        label: Text(v ? 'Reminder date' : 'Enquiry date'),
                        selected: due == v,
                        onSelected: (_) => change(() => due = v),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final a in [
                  'Today',
                  'Yesterday',
                  'Last 7 days',
                  'Choose date',
                  'Date range',
                  'All dates',
                ])
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(a),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pop(ctx, a),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (action == null || !mounted) return;
    if (action == 'All dates') {
      dateFilter(null, false);
      return;
    }
    final first = DateTime(2000), last = DateTime(2200);
    DateTimeRange? range;
    if (action == 'Date range') {
      range = await showDateRangePicker(
        context: context,
        firstDate: first,
        lastDate: last,
        initialDateRange: period,
      );
    } else {
      final chosen = action == 'Choose date'
          ? await showDatePicker(
              context: context,
              initialDate: period?.start ?? today,
              firstDate: first,
              lastDate: last,
            )
          : action == 'Yesterday'
          ? yesterday
          : today;
      if (chosen != null) {
        range = DateTimeRange(
          start: action == 'Last 7 days'
              ? DateTime(today.year, today.month, today.day - 6)
              : chosen,
          end: chosen,
        );
      }
    }
    if (range != null && mounted) dateFilter(range, due);
  }

  Widget dateControl() {
    final r = period;
    final title = r == null
        ? 'All dates'
        : '${byReminder ? "Reminder" : "Enquiry"} · ${fullDay(r.start)}${r.start == r.end ? "" : " – ${fullDay(r.end)}"}';
    return Row(
      children: [
        Flexible(
          child: TextButton.icon(
            onPressed: chooseDates,
            icon: const Icon(Icons.date_range_outlined, size: 19),
            label: Text(title),
          ),
        ),
        if (r != null)
          IconButton(
            tooltip: 'Clear dates',
            onPressed: () => dateFilter(null, false),
            icon: const Icon(Icons.close, size: 18),
          ),
      ],
    );
  }
}

