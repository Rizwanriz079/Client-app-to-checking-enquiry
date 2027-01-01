part of 'main.dart';

const phoneHint = 'Enter exactly 10 digits';
bool tenDigits(String value) => RegExp(r'^[0-9]{10}$').hasMatch(value);

String localNumber(String raw) {
  final compact = raw.replaceAll(RegExp(r'[\s()-]'), '');
  if (RegExp(r'^\+?91[0-9]{10}$').hasMatch(compact)) {
    return compact.substring(compact.length-10);
  }
  return RegExp(r'^[0-9]{0,10}$').hasMatch(compact) ? compact : raw;
}

// Reject excess digits instead of saving the wrong end of a pasted number.
final phoneInputs = <TextInputFormatter>[
  TextInputFormatter.withFunction((old, next) {
    if (next.text == old.text) return next;
    final clean = localNumber(next.text);
    if (!RegExp(r'^[0-9]{0,10}$').hasMatch(clean)) {
      if (old.text.length > 10 && next.text.length < old.text.length) return next;
      return old;
    }
    return clean == next.text ? next : TextEditingValue(
      text: clean, selection: TextSelection.collapsed(offset:clean.length));
  }),
];

bool validDecimal(String text,{int digits=12}) =>
    RegExp(r'^[0-9]+(?:[.][0-9]{1,2})?$').hasMatch(text) &&
    text.split('.').first.length<=digits;

final decimalInputs = <TextInputFormatter>[
  TextInputFormatter.withFunction((old,next) {
    final s=next.text;
    if(RegExp(r'^[0-9]*(?:[.][0-9]{0,2})?$').hasMatch(s))return next;
    if(RegExp(r'^[0-9]{1,3}(?:,[0-9]{2})*,[0-9]{3}(?:[.][0-9]{1,2})?$').hasMatch(s)){
      final v=s.replaceAll(',','');
      return TextEditingValue(text:v,selection:TextSelection.collapsed(offset:v.length));
    }
    return old;
  }),
];

class Editor extends StatefulWidget {
  final CloudTeam? team;
  final Task? task;
  final int id;
  final bool quote;
  final bool allowArchive;
  final Rules? rules;
  final VoidCallback? openQuote;
  const Editor({
    super.key,
    this.team,
    this.quote = false,
    this.allowArchive = false,
    this.rules,
    this.openQuote,
    this.task,
    required this.id,
  });
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  late final t = widget.task;
  late final name = TextEditingController(text: t?.name),
      site = TextEditingController(text: t?.site);
  final note = TextEditingController();
  final durationText = TextEditingController();
  late DateTime? picked = DateTime.tryParse(t?.extras['expectedStart'] ?? '');
  DateTime? get expected => durationText.text.trim().isNotEmpty
      ? remarkDate(durationText.text, received)
      : picked ?? remarkDate(note.text, received);
  Heat? get heat => expected == null
      ? (durationText.text.trim().isEmpty ? t?.heat : null)
      : Heat.forStart(received, expected!);
  bool contacted = false;
  late Activity stage = t?.stage ?? Activity.enquiry;
  late DateTime? custom = t?.due;
  int? hours;
  late bool daily = t?.repeat ?? true;
  String error = '';
  late DateTime received = t?.enquiryDate ?? DateTime.now();
  late bool business = t?.extras['b2b'] == true;
  late bool consent =
      t?.extras['waConsent'] == true &&
      t?.extras['waNumber'] == whatsappPhone(phone.text);
  late final businessName = TextEditingController(
    text: t?.extras['businessName'],
  );
  late int? inspector = t?.extras.containsKey('qcId') == true
      ? t!.extras['qcId']
      : widget.team?.config['qcId'];
  bool showSource = false;
  String? chosenSource;
  Set<String> get matches => detectSources(note.text);
  String get source =>
      chosenSource ??
      (t?.source != 'Direct' && t != null
          ? t!.source
          : matches.length == 1
          ? matches.single
          : 'Direct');
  String? get group => leadGroup(source, business);
  bool get ambiguous =>
      chosenSource == null &&
      (t?.source ?? 'Direct') == 'Direct' &&
      matches.length > 1;
  late final referrer = TextEditingController(text: t?.extras['referrer']),
      gst = TextEditingController(text: t?.extras['gst']),
      qc = TextEditingController(text: t?.extras['qc']);
  late final agreed = TextEditingController(
    text: t?.extras['agreed']?.toString(),
  );
  late final checks = Data.from(t?.extras['checks'] ?? {});
  bool get qcEnabled => widget.team?.quality ?? false;
  bool get quoteEnabled => widget.team?.quotes ?? true;
  bool followed = false;
  bool submitted = false;

  void selectStage(Activity? value) {
    if (value == null || stage == value) return;
    setState(() {
      stage = value;
      if (custom == t?.due && custom?.isAfter(DateTime.now()) == false) {
        custom = null;
      }
      error = '';
    });
  }

  List<Activity> get suggestions => [
    if (t!.job) ...[
      if (t!.stage == Activity.confirmed) Activity.roofing,
      if (qcEnabled && t!.stage == Activity.roofing) Activity.quality,
    ] else ...[
      if (t!.stage == Activity.enquiry || t!.stage == Activity.missed)
        Activity.interested,
      if (t!.stage != Activity.visit) Activity.visit,
      if (quoteEnabled && t!.stage != Activity.quoted && t!.stage != Activity.waiting)
        Activity.quoted,
      if (t!.stage == Activity.quoted) Activity.waiting,
      Activity.confirmed,
      Activity.rejected,
    ],
  ];
  int get minutes => hours != null
      ? hours! * 60
      : (widget.rules ?? Rules()).delay(stage, heat);
  Future<void> closeRecord(Activity status) async {
    final title = status == Activity.done
        ? 'Complete project'
        : 'Close enquiry';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('$title?'),
        content: const Text('This stops future reminders for this record.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      setState(() => stage = status);
      save();
    }
  }

  @override
  void dispose() {
    businessName.dispose();
    name.dispose();
    agreed.dispose();
    for (final c in [phone, project, area, rate, labour, referrer, gst, qc]) {
      c.dispose();
    }
    site.dispose();
    durationText.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> pick() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 5),
    );
    if (date == null || !mounted) return;
    final clock = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        custom ?? now.add(Duration(minutes: minutes)),
      ),
    );
    if (clock != null && mounted) {
      setState(() {
        custom = DateTime(
          date.year,
          date.month,
          date.day,
          clock.hour,
          clock.minute,
        );
        hours = null;
        error = '';
      });
    }
  }

  void save() {
    if (submitted) return;
    final now = DateTime.now();
    if (!tenDigits(phone.text)) {
      setState(()=>error=phoneHint);
      return;
    }
    if (agreed.text.isNotEmpty && !validDecimal(agreed.text)) {
      setState(() => error = 'Check agreed value');
      return;
    }
    if (name.text.trim().isEmpty) {
      setState(() => error = 'Enter a client name');
      return;
    }
    if (stage.hours > 0 &&
        custom != null &&
        !custom!.isAfter(now) &&
        custom != t?.due) {
      setState(() => error = 'Choose a future reminder or mark done');
      return;
    }
    if ([area, rate, labour].any((c) => c.text.isNotEmpty && !validDecimal(c.text))) {
      setState(() => error = "Check area and rates");
      return;
    }
    if (durationText.text.trim().isNotEmpty && expected == null) {
      setState(
        () => error = 'Enter a duration such as 45 days or pick a date.',
      );
      return;
    }
    if (ambiguous) {
      setState(() => error = 'Choose a source to confirm the category.');
      return;
    }
    final base = Task(
      widget.id,
      name.text.trim(),
      site.text.trim(),
      t?.stage ?? stage,
      now,
      daily,
      t?.history ?? [],
      extras: {
        ...?t?.extras,
        if (contacted && !(t?.repeatedCall(now, note.text) ?? false)) 'contactMark': now.toUtc().toIso8601String(),
        'expectedStart': expected?.toIso8601String(),
        'source': source,
        'category': group,
        'b2b': business || source == 'B2B',
        'businessName': business || source == 'B2B'
            ? businessName.text.trim()
            : '',
        'waConsent': consent && whatsappPhone(phone.text) != null,
        'waNumber': consent ? whatsappPhone(phone.text) : null,
        'waAt': consent
            ? (t?.extras['waConsent'] == true &&
                      t?.extras['waNumber'] == whatsappPhone(phone.text)
                  ? t?.extras['waAt']
                  : now.toUtc().toIso8601String())
            : null,
        if (qcEnabled &&
            stage == Activity.quality &&
            widget.team != null &&
            (widget.team!.admin || t?.extras.containsKey('qcId') != true)) ...{
          'qcId': inspector,
          'qcName': widget.team!.admin
              ? inspectorName(widget.team!, inspector)
              : widget.team!.config['qcName'] ?? 'Lead owner',
        },
        'agreed': agreed.text,
        'checks': checks,
        'referrer': referrer.text.trim(),
        'gst': gst.text.trim(),
        'qc': qc.text.trim(),
      },
      heat: heat,
      received: received,
      followed: t?.followed,
      phone: phone.text.trim(),
      project: project.text.trim(),
      area: value(area),
      rate: value(rate),
      labour: value(labour),
    );
    submitted = true;
    Navigator.pop(
      context,
      base.update(
        stage,
        now,
        at: stage.hours == 0
            ? null
            : custom ?? now.add(Duration(minutes: minutes)),
        note: note.text.trim(),
        edit: t != null,
        contacted: followed || (contacted && t != null),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final when = custom ?? now.add(Duration(minutes: minutes));
    final date = DateUtils.isSameDay(when, now)
        ? 'Today'
        : DateUtils.isSameDay(when, now.add(const Duration(days: 1)))
        ? 'Tomorrow'
        : '${when.day} ${months[when.month - 1]}';
    Widget field(
      TextEditingController c,
      String title, {
      bool number = false,
    }) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: TextField(
        controller: c,
        inputFormatters: c==phone ? phoneInputs : number ? decimalInputs : null,
        keyboardType: c == phone
            ? TextInputType.phone
            : number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        onChanged: (_) => setState(() {
          if (c == phone) {
            consent = false;
            if(error==phoneHint) error='';
          }
        }),
        decoration: InputDecoration(
          labelText: title,
          counterText:c==phone ? '${phone.text.length}/10' : null,
          errorText:c==phone && (phone.text.isNotEmpty || error==phoneHint) && !tenDigits(phone.text) ? phoneHint : null,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 15,
          ),
        ),
      ),
    );
    Widget pair(Widget a, Widget b) => LayoutBuilder(
      builder: (_, bounds) =>
          bounds.maxWidth < 330 ||
              MediaQuery.textScalerOf(context).scale(14) > 17
          ? Column(children: [a, b])
          : Row(
              children: [
                Expanded(child: a),
                const SizedBox(width: 10),
                Expanded(child: b),
              ],
            ),
    );
    final fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        section(context, Icons.person_outline, 'Client details'),
        field(name, 'Client name'),
        field(phone, 'Phone'),
        field(site, 'Location'),
        field(project, 'Project'),
        const SizedBox(height: 8),
        InkWell(
          key: const ValueKey('enquiryDate'),
          borderRadius: BorderRadius.circular(10),
          onTap: () async {
            final d = await showDatePicker(
              context: context,
              initialDate: received,
              firstDate: DateTime(2000),
              lastDate: DateTime.now(),
            );
            if (d != null && mounted) setState(() => received = d);
          },

          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Row(
              children: [
                const Expanded(child: Text('Enquiry date')),
                Flexible(
                  child: Text(
                    fullDay(received),
                    style: type(
                      14,
                      color: lookOf(context).main,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.calendar_today_outlined,
                  size: 18,
                  color: lookOf(context).main,
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        SwitchListTile(
          key: const ValueKey('sourceButton'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text('Source · $source'),
          value: showSource,
          onChanged: (v) => setState(() => showSource = v),
        ),
        if (showSource) ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            key: ValueKey(source),
            isExpanded: true,
            initialValue: source,
            decoration: const InputDecoration(labelText: 'Enquiry source'),
            items: [
              for (final v in {
                source,
                'Direct',
                ...groups.keys,
                'Shop',
                'Interior designer',
                'Other',
              })
                DropdownMenuItem(value: v, child: Text(v)),
            ],
            onChanged: (v) => setState(() => chosenSource = v!),
          ),
          field(referrer, 'Referred by / organisation'),
          field(gst, 'GSTIN (optional)'),

          const SizedBox(height: 8),
        ],
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('Business customer (B2B)'),
          value: business || source == 'B2B',
          onChanged: source == 'B2B'
              ? null
              : (v) => setState(() => business = v),
        ),
        if (business || source == 'B2B')
          field(businessName, 'Company or shop name'),

        pair(
          field(agreed, 'Agreed value ₹', number: true),
          field(area, 'Roof area · sq ft', number: true),
        ),
      ],
    );
    final selected = custom == null
        ? (minutes % 60 == 0 ? minutes ~/ 60 : -1)
        : 0;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        14,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 32,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t == null ? 'New enquiry' : 'Update enquiry',
                  style: heading,
                ),
              ),
              if (widget.team?.voice ?? true)
                Mic(
                  team: widget.team,
                  onText: (v) => setState(() {
                    final previousNumber = whatsappPhone(phone.text);
                    fillSpoken(v, {
                      'name': name,
                      'phone': phone,
                      'site': site,
                      'project': project,
                      'area': area,
                      'note': note,
                      'rate': rate,
                      'labour': labour,
                    });
                    if (previousNumber != whatsappPhone(phone.text))
                      consent = false;
                  }),
                ),
              CloseButton(onPressed: () => Navigator.pop(context)),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (_, bounds) {
              final left = box(context, [
                if (t == null)
                  fields
                else
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: lookOf(context).soft,
                      radius: 25,
                      child: Text(t!.name.characters.first.toUpperCase()),
                    ),
                    title: Text(
                      t!.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      t!.location.isEmpty ? 'Edit client details' : t!.location,
                    ),
                    children: [fields],
                  ),
                if (t != null)
                  Wrap(
                    spacing: 4,
                    children: [
                      TextButton.icon(
                        onPressed: () => contact(context, t!),
                        icon: const Icon(Icons.call_outlined, size: 18),
                        label: const Text('Call'),
                      ),
                      if (widget.team?.leadChat ?? true)
                        TextButton.icon(
                        onPressed: () => openLeadChat(context,t!),
                        icon: const Icon(Icons.chat_outlined, size: 18),
                        label: const Text('WhatsApp'),
                      ),
                      if (widget.openQuote != null)
                        TextButton.icon(
                          onPressed: widget.openQuote,
                          icon: const Icon(
                            Icons.description_outlined,
                            size: 18,
                          ),
                          label: const Text('Quote'),
                        ),
                    ],
                  ),
              ], pad: 14);
              final right = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  box(context, [
                    section(
                      context,
                      Icons.event_outlined,
                      'Expected work start',
                    ),
                    TextField(
                      controller: durationText,
                      onChanged: (_) => setState(() => picked = null),
                      decoration: const InputDecoration(
                        labelText: 'Start in',
                        hintText: '4 weeks or 45 days',
                        helperText: 'For example, 4 weeks or 45 days.',
                        helperMaxLines: 2,
                      ),
                    ),
                    if (heat != null)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.circle, color: priority(heat)),
                        title: Text(heat!.label),
                        subtitle: Text(heat!.window),
                      ),
                    TextButton(
                      onPressed: () async {
                        final date = await showDatePicker(
                          context: context,
                          firstDate: received,
                          lastDate: DateTime(2200),
                          initialDate:
                              expected == null || expected!.isBefore(received)
                              ? received
                              : expected,
                        );
                        if (mounted && date != null)
                          setState(() {
                            durationText.clear();
                            picked = date;
                          });
                      },
                      child: Text(
                        expected == null
                            ? 'Pick expected date'
                            : fullDay(expected!),
                      ),
                    ),
                  ], pad: 14),
                  box(context, [
                    section(
                      context,
                      Icons.event_note_outlined,
                      'Activity & follow-up',
                    ),
                    if (t != null) ...[
                      Text('Saved stage · ${t!.stage.label}'),
                      if (t!.followed != null)
                        Text('Last follow-up · ${stamp(t!.followed!.toLocal())}'),
                      const SizedBox(height: 14),
                    ],
                    DropdownButtonFormField<Activity>(
                      key: ValueKey(stage),
                      isExpanded: true,
                      initialValue: stage,
                      decoration: InputDecoration(
                        labelText: t == null ? 'Latest activity' : 'Next stage',
                      ),
                      items: [
                        for (final a in Activity.values)
                          if ((a.hours > 0 ||
                                  a == Activity.rejected ||
                                  a == stage) &&
                              (qcEnabled ||
                                  a != Activity.quality ||
                                  a == stage) &&
                              (quoteEnabled ||
                                  a != Activity.quoted ||
                                  a == stage))
                            DropdownMenuItem(
                              value: a,
                              child: Text(
                                (!qcEnabled && a == Activity.quality ||
                                        !quoteEnabled && a == Activity.quoted)
                                    ? 'Previous activity'
                                    : a.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                      ],
                      onChanged: selectStage,
                    ),
                    if (t != null && t!.open) ...[
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final a in suggestions)
                            ChoiceChip(
                              key: ValueKey('stage-${a.name}'),
                              label: Text(a.label),
                              selected: stage == a,
                              onSelected: (_) => selectStage(a),
                            ),
                        ],
                      ),
                      Text(stage.hours == 0
                          ? 'Saving will stop reminders for this enquiry.'
                          : stage == Activity.interested && !quoteEnabled
                          ? 'Next step · Arrange a site visit'
                          : 'Next step · ${stage.action}'),
                      if (!contacted && stage.hours > 0)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Log a new follow-up'),
                          subtitle: const Text('Already logged? Leave this off.'),
                          value: followed,
                          onChanged: (v) => setState(() {
                            followed = v == true;
                            if (followed && custom == t!.due &&
                                !t!.due.isAfter(DateTime.now())) custom = null;
                          }),
                        ),
                    ],
                    if (widget.team != null)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('I spoke with this customer'),
                        subtitle: const Text('Also logs this contact for the attendance report.'),
                        value: contacted,
                        onChanged: (v) => setState(() {
                          contacted = v == true;
                          if (contacted) {
                            followed = false;
                            if (custom == t?.due && custom?.isAfter(DateTime.now()) == false) custom = null;
                          }
                        }),
                      ),
                    if (stage.hours > 0) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Remind me in',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                          PopupMenuButton<int>(
                            tooltip: 'Quick schedule',
                            onSelected: (n) => setState(() {
                              custom = DateTime(
                                now.year,
                                now.month,
                                now.day + n,
                                10,
                              );
                              hours = null;
                              error = '';
                            }),
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 1,
                                child: Text('Tomorrow, 10 AM'),
                              ),
                              PopupMenuItem(
                                value: 7,
                                child: Text('In a week, 10 AM'),
                              ),
                            ],
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '10 AM',
                                    style: type(
                                      14,
                                      color: lookOf(context).main,
                                    ),
                                  ),
                                  const Icon(Icons.arrow_drop_down),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      LayoutBuilder(
                        builder: (context, b) {
                          final count =
                              b.maxWidth >= 345 &&
                                  MediaQuery.textScalerOf(context).scale(14) <=
                                      15
                              ? 6
                              : b.maxWidth >= 228 &&
                                    MediaQuery.textScalerOf(context)
                                            .scale(14) <=
                                        19
                              ? 3
                              : 2;
                          return Wrap(
                            spacing: 6,
                            runSpacing: 5,
                            children: [
                              for (final h in [4, 5, 13, 24, 36, 0])
                                SizedBox(
                                  width: (b.maxWidth - 6 * (count - 1)) / count,
                                  child: OutlinedButton(
                                    onPressed: () => h == 0
                                        ? pick()
                                        : setState(() {
                                            custom = null;
                                            hours = h;
                                            error = '';
                                          }),
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(0, 40),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 1,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      backgroundColor: selected == h
                                          ? lookOf(context).main
                                          : Colors.white,
                                      foregroundColor: selected == h
                                          ? Colors.white
                                          : ink,
                                      side: BorderSide(
                                        color: selected == h
                                            ? lookOf(context).main
                                            : line,
                                      ),
                                    ),
                                    child: Text(
                                      h == 0 ? 'Custom' : '${h}h',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 6),
                      Material(
                        color: lookOf(context).soft,
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          onTap: pick,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.notifications_none,
                                  size: 20,
                                  color: lookOf(context).main,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${when.isBefore(now) ? "Overdue · " : ""}$date at ${clockText(when)}',
                                    style: type(14, weight: FontWeight.w600),
                                  ),
                                ),
                                const Icon(
                                  Icons.edit_calendar_outlined,
                                  size: 19,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Repeat daily if pending'),
                        value: daily,
                        onChanged: (v) => setState(() => daily = v),
                      ),
                    ],
                    field(note, 'Activity note'),
                  ], pad: 14),
                  if (t != null && t!.open && stage.hours > 0)
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        if (!t!.job)
                          TextButton(
                            onPressed: () => closeRecord(Activity.closed),
                            child: const Text('Close enquiry'),
                          ),
                        if (t!.job)
                          TextButton(
                            onPressed: () => closeRecord(Activity.done),
                            child: const Text('Complete project'),
                          ),
                      ],
                    ),
                  if (qcEnabled &&
                      stage == Activity.quality &&
                      widget.team != null)
                    widget.team!.admin
                        ? inspectorField(
                            widget.team!,
                            inspector,
                            (v) => setState(() => inspector = v),
                          )
                        : Text(
                            "QC inspector · ${t?.extras['qcName'] ?? widget.team!.config['qcName'] ?? 'Lead owner'}",
                          ),
                  if (qcEnabled && stage == Activity.quality)
                    ExpansionTile(
                      leading: const Icon(Icons.fact_check_outlined),
                      subtitle: Text(
                        '${checks.values.where((v) => v != null && v != "Pending").length} of 10 reviewed',
                      ),
                      childrenPadding: const EdgeInsets.symmetric(vertical: 14),
                      title: const Text('Quality inspection'),
                      children: [
                        for (final k in [
                          'Measurements and pitch verified',
                          'Frame and supports inspected',
                          'Sheets aligned and undamaged',
                          'Fixings and overlaps checked',
                          'Ridges and flashings sealed',
                          'Drainage checked',
                          'Leak test recorded',
                          'Debris removed',
                          'Defects resolved',
                          'Customer handover',
                        ])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  k,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                const SizedBox(height: 6),
                                DropdownButtonFormField<String>(
                                  initialValue: checks[k] ?? 'Pending',
                                  isExpanded: true,
                                  items: [
                                    for (final v in [
                                      'Pending',
                                      'Pass',
                                      'Fail',
                                      'N/A',
                                    ])
                                      DropdownMenuItem(
                                        value: v,
                                        child: Text(v),
                                      ),
                                  ],
                                  onChanged: (v) =>
                                      setState(() => checks[k] = v),
                                ),
                              ],
                            ),
                          ),
                        field(qc, 'Inspection notes / corrective work'),
                      ],
                    ),

                  if (ambiguous)
                    Wrap(
                      spacing: 8,
                      children: [
                        const Text('Confirm the source'),
                        for (final v in matches)
                          ActionChip(
                            label: Text(v),
                            onPressed: () => setState(() => chosenSource = v),
                          ),
                      ],
                    )
                  else if (group != null || heat != null)
                    Wrap(
                      spacing: 8,
                      children: [
                        if (group != null)
                          Chip(label: Text('Category $group · $source')),
                        if (heat != null) Chip(label: Text(heat!.label)),
                      ],
                    ),
                  if (quoteEnabled)
                    ExpansionTile(
                      leading: const Icon(Icons.request_quote_outlined),
                      subtitle: const Text(
                        'Area, material and installation rates',
                      ),
                      initiallyExpanded:
                          widget.quote || stage == Activity.quoted,
                      title: const Text('Quotation'),
                      children: [
                        const Text('Enter roof area in Client details.'),
                        field(rate, 'Sheets · ₹ per sq ft', number: true),
                        field(
                          labour,
                          'Installation · ₹ per sq ft',
                          number: true,
                        ),
                        if (value(area) > 0) ...[
                          SelectableText(estimate),
                          TextButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: estimate),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Estimate copied'),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.copy),
                            label: const Text('Copy estimate'),
                          ),
                        ] else
                          const Text(
                            'Enter the area to calculate an estimate.',
                          ),
                      ],
                    ),
                  if (t != null)
                    ExpansionTile(
                      title: const Text('History'),
                      children: [
                        for (final line in t!.history)
                          ListTile(title: Text(line)),
                      ],
                    ),
                  const SizedBox(height: 6),
                  if (widget.team != null)
                    CheckboxListTile(
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Customer agreed to WhatsApp offers'),
                      value: consent && whatsappPhone(phone.text) != null,
                      onChanged: whatsappPhone(phone.text) == null
                          ? null
                          : (v) => setState(() => consent = v == true),
                    ),
                  if (error.isNotEmpty)
                    Text(error, style: const TextStyle(color: Colors.red)),
                  FilledButton(
                    onPressed: save,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      stage == Activity.rejected
                          ? 'Close as not interested'
                          : stage == Activity.confirmed && t?.stage != stage
                          ? 'Confirm work'
                          : t != null && t!.stage != stage
                          ? 'Save · ${stage.label}'
                          : t == null
                          ? 'Save enquiry'
                          : 'Save changes',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (t != null && widget.allowArchive)
                    TextButton.icon(
                      icon: const Icon(Icons.delete_outline, color: red),
                      label: const Text(
                        'Move to deleted records',
                        style: TextStyle(color: red),
                      ),
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (c) => AlertDialog(
                            title: Text('Remove ${t!.name}?'),
                            content: const Text(
                              'Restore it later from Leads → Deleted records. Unsaved changes will be discarded.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(c),
                                child: const Text('Cancel'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(c, true),
                                child: const Text('Move to bin'),
                              ),
                            ],
                          ),
                        );
                        if (ok == true && mounted)
                          Navigator.pop(
                            context,
                            Task.read({
                              ...t!.toJson(),
                              'extras': {
                                ...t!.extras,
                                'removedAt': DateTime.now()
                                    .toUtc()
                                    .toIso8601String(),
                                'removedBy':
                                    widget.team?.state['name'] ?? 'Super Admin',
                              },
                            }),
                          );
                      },
                    ),
                ],
              );
              if (bounds.maxWidth < 760)
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [left, right],
                );
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: left),
                  const SizedBox(width: 18),
                  Expanded(child: right),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  late final phone = TextEditingController(text:localNumber(t?.phone??'')),
      project = TextEditingController(text: t?.project),
      area = TextEditingController(
        text: t == null || t!.area == 0 ? '' : t!.area.toString(),
      ),
      rate = TextEditingController(text: (t?.rate ?? 85).toString()),
      labour = TextEditingController(text: (t?.labour ?? 300).toString());
  double value(TextEditingController c) =>
      c.text.isEmpty ? 0 : double.tryParse(c.text.replaceAll(',', '')) ?? -1;
  String get estimate {
    final a = value(area), s = value(rate), l = value(labour);
    return 'Hi ${name.text},\n${project.text} · ${site.text}\n${area.text} sq ft\n1. Sheets only at ${rupees(s)}/sq ft: ${rupees(a * s)}\n2. Sheets + fabrication and installation at an additional ${rupees(l)}/sq ft: ${rupees(a * (s + l))}\nSteel and structural materials excluded. Colour does not affect rates. Estimate subject to exact site measurements.';
  }
}

String rupees(double v) {
  final parts = v.toStringAsFixed(2).split('.');
  var n = parts.first;
  if (n.length > 3) {
    var end = n.substring(n.length - 3);
    n = n.substring(0, n.length - 3);
    while (n.length > 2) {
      end = '${n.substring(n.length - 2)},$end';
      n = n.substring(0, n.length - 2);
    }
    n = '$n,$end';
  }
  return '₹$n${parts.length > 1 && parts.last != "00" ? ".${parts.last}" : ""}';
}

class LeadWindows extends StatelessWidget {
  final Heat? selected;
  final ValueChanged<Heat?>? choose;
  const LeadWindows({super.key, this.selected, this.choose});
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final h in Heat.values)
        ListTile(
          leading: Icon(
            Icons.circle,
            size: 14,
            color: [red, Colors.orange, Colors.blue][h.index],
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          selected: selected == h,
          selectedTileColor: lookOf(context).soft,
          title: Text(h.label),
          subtitle: Text(h.window),
          trailing: choose == null
              ? null
              : Icon(
                  selected == h
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                ),
          onTap: choose == null
              ? null
              : () => choose!(selected == h ? null : h),
        ),
    ],
  );
}


