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
  AlertTone get tone => AlertTone.values.where((t)=>t.name==values['tone']).firstOrNull ?? AlertTone.chime;
  int get hour => values['hour'];
  int get minute => values['minute'] ?? 0;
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
            Future<void> preview(AlertTone tone) async {
              try{
                final p=player??=audio.AudioPlayer();
                await p.stop();
                final bytes=await rootBundle.load('android/app/src/main/res/raw/${tone.resource}.wav');
                if(!ctx.mounted)return;
                await p.play(audio.BytesSource(bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes),mimeType:'audio/wav'));
              } catch(_){
                if(ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content:Text('Cannot play preview. Try a test notification.')));
              }
            }
            Widget choice(String key,String label,List<int> options) {
              final selected=draft.values[key] as int;
              final color=Theme.of(ctx).colorScheme.primary;
              return ListTile(
                title:Text(label,style:type(15)),
                trailing:Container(
                  padding:const EdgeInsets.symmetric(horizontal:12,vertical:9),
                  decoration:panel(color:lookOf(ctx).soft,radius:12),
                  child:Row(mainAxisSize:MainAxisSize.min,children:[
                    Text(durationLabel(selected),style:type(14,color:color,weight:FontWeight.bold)),
                    const SizedBox(width:6),Icon(Icons.schedule,size:17,color:color),
                  ])),
                onTap:()async{
                  final value=await showModalBottomSheet<int>(context:ctx,showDragHandle:true,useSafeArea:true,
                    builder:(sheet)=>SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(20,0,20,24),
                    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                      Text(label,style:heading),
                      const SizedBox(height:5),
                      const Text('Choose how long to wait before the next follow-up.'),
                      const SizedBox(height:16),
                      Wrap(spacing:8,runSpacing:8,children:[
                        for(final v in options) ChoiceChip(
                          label:Text(durationLabel(v)),selected:v==selected,
                          onSelected:(_)=>Navigator.pop(sheet,v)),
                      ]),
                    ]))));
                  if(value!=null && ctx.mounted)update(()=>draft.values[key]=value);
                },
              );
            }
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
                              SwitchListTile(
                                title: const Text('Evening check'),
                                subtitle: const Text('Review pending follow-ups'),
                                value: draft.hour != 0,
                                onChanged:(on)=>update(()=>draft.values['hour']=on?18:0),
                              ),
                              if(draft.hour != 0)
                                ListTile(
                                  leading: const Icon(Icons.schedule),
                                  title: Text(clockText(DateTime(2026,1,1,draft.hour,draft.minute))),
                                  trailing: const Icon(Icons.edit_outlined),
                                  onTap:() async {
                                    final time=await showTimePicker(context:ctx,
                                      helpText:'Choose evening check time',
                                      initialTime:TimeOfDay(hour:draft.hour,minute:draft.minute));
                                    if(time==null || !ctx.mounted)return;
                                    if(time.hour<12){
                                      ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content:Text('Choose a PM time for the evening check.')));
                                      return;
                                    }
                                    update((){
                                      draft.values['hour']=time.hour;
                                      draft.values['minute']=time.minute;
                                    });
                                  },
                                ),
                              if(!kIsWeb) ...[
                                const Divider(),
                                const ListTile(title:Text('Reminder sound'),subtitle:Text('Tap play to preview. Save reminders to apply.')),
                                for(final tone in AlertTone.values)
                                  ListTile(
                                    selected:draft.tone==tone,
                                    selectedTileColor:lookOf(ctx).soft,
                                    leading:Icon(draft.tone==tone?Icons.check_circle:Icons.radio_button_unchecked),
                                    title:Text(tone.label),
                                    subtitle:Text(tone.hint),
                                    trailing:IconButton(tooltip:'Play ${tone.label}',icon:const Icon(Icons.play_circle_outline),onPressed:()=>preview(tone)),
                                    onTap:()=>update(()=>draft.values['tone']=tone.name),
                                  ),
                                ListTile(
                                  leading:const Icon(Icons.notifications_active_outlined),
                                  title:const Text('Send test notification'),
                                  subtitle:const Text('Uses notification volume'),
                                  onTap:() async {
                                    await refresh(ask:true,test:draft.tone);
                                    if(ctx.mounted) {
                                      update((){});
                                      ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content:Text(issue.isEmpty?'Test sent. If silent, check Customer follow-ups in notification settings.':issue)));
                                    }
                                  },
                                ),
                                ListTile(leading:const Icon(Icons.settings_outlined),
                                  title:const Text('Notification settings'),
                                  trailing:const Icon(Icons.open_in_new),
                                  onTap:()=>AppSettings.openAppSettings(type:AppSettingsType.notification)),
                              ],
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
                            'Ashcrest Roofings ${const String.fromEnvironment("FLUTTER_BUILD_NAME",defaultValue:"1.17.0")}',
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
                                signingOut=true;
                                await chain;
                                if(!kIsWeb) {
                                  try { await service.plugin.cancelAll(); } catch (_) {}
                                }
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



