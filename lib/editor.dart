part of 'main.dart';

class Editor extends StatefulWidget {
  final Task? task;
  final int id;
  final bool quote;
  const Editor({super.key, this.quote = false, this.task, required this.id});
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  late final t = widget.task;
  late final name = TextEditingController(text: t?.name),
      site = TextEditingController(text: t?.site);
  final note = TextEditingController();
  late Heat? heat = t?.heat;
  late Activity stage = t?.stage ?? Activity.enquiry;
  late DateTime? custom = t?.due;
  int? hours;
  late bool daily = t?.repeat ?? true;
  String error = '';
  @override
  void dispose() {
    name.dispose();
    for (final c in [phone, project, area, rate, labour]) {
      c.dispose();
    }
    site.dispose();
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
      initialTime: TimeOfDay.now(),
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
      });
    }
  }

  void save() {
    final now = DateTime.now();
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
    if ([area, rate, labour].any((c) => value(c) < 0 || !value(c).isFinite)) {
      setState(() => error = "Check area and rates");
      return;
    }
    final base = Task(
      widget.id,
      name.text.trim(),
      site.text.trim(),
      stage,
      now,
      daily,
      t?.history ?? [],
      heat: heat,
      phone: phone.text.trim(),
      project: project.text.trim(),
      area: value(area),
      rate: value(rate),
      labour: value(labour),
    );
    Navigator.pop(
      context,
      base.update(
        stage,
        now,
        at: stage.hours == 0
            ? null
            : custom ?? now.add(Duration(hours: hours ?? stage.hours)),
        note: note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final when = custom ?? now.add(Duration(hours: hours ?? stage.hours));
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
      padding: const EdgeInsets.only(top: 12),
      child: TextField(
        controller: c,
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: title,
          suffixIcon: number
              ? null
              : Mic(onText: (v) => setState(() => c.text = v)),
        ),
      ),
    );
    final fields = Column(
      children: [
        field(name, 'Client name'),
        field(phone, 'Phone'),
        field(site, 'Location'),
        field(project, 'Project'),
        field(area, 'Roof area · sq ft', number: true),
      ],
    );
    final selected = custom == null ? (hours ?? stage.hours) : 0;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        18,
        6,
        18,
        MediaQuery.viewInsetsOf(context).bottom + 32,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: BackButton(onPressed: () => Navigator.pop(context)),
          ),
          Text(t == null ? 'New enquiry' : 'Set reminder', style: heading),
          if (t == null)
            fields
          else
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: const Color(0xffc1e8df),
                radius: 25,
                child: Text(t!.name.characters.first.toUpperCase()),
              ),
              title: Text(
                t!.name,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              subtitle: Text(
                t!.location.isEmpty ? 'Edit client details' : t!.location,
              ),
              children: [fields],
            ),
          const SizedBox(height: 15),
          const Text('Lead category'),
          Wrap(
            spacing: 8,
            children: [
              for (final h in Heat.values)
                ChoiceChip(
                  label: Text(h.label),
                  selected: heat == h,
                  onSelected: (v) => setState(() => heat = v ? h : null),
                ),
            ],
          ),
          const SizedBox(height: 15),
          DropdownButtonFormField<Activity>(
            isExpanded: true,
            initialValue: stage,
            decoration: const InputDecoration(labelText: 'Latest activity'),
            items: [
              for (final a in Activity.values)
                DropdownMenuItem(
                  value: a,
                  child: Text(a.label, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (a) => setState(() {
              stage = a!;
              custom = null;
              hours = null;
              error = '';
            }),
          ),
          if (stage.hours > 0) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Remind me in',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22),
              ),
            ),
            LayoutBuilder(
              builder: (_, b) => Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final h in [4, 5, 13, 24, 36, 0])
                    SizedBox(
                      width: (b.maxWidth - 10) / 2,
                      child: OutlinedButton(
                        onPressed: () => h == 0
                            ? pick()
                            : setState(() {
                                custom = null;
                                hours = h;
                                error = '';
                              }),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 56),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                          backgroundColor: selected == h ? teal : Colors.white,
                          foregroundColor: selected == h
                              ? Colors.white
                              : Colors.black87,
                          side: BorderSide(
                            color: selected == h ? teal : Colors.black26,
                          ),
                        ),
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              h == 0 ? 'Custom' : '$h hours',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (selected == h)
                              const Icon(Icons.check, size: 20),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: Color(0xffe2f5ef),
                child: Icon(Icons.notifications_none, color: teal),
              ),
              title: Text(
                '${when.isBefore(now) ? "Overdue · " : ""}$date at ${clockText(when)}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            const Divider(),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: Colors.white,
              activeTrackColor: Colors.green,
              title: const Text(
                'Repeat if still pending',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: const Text('Every 24 hours while pending'),
              value: daily,
              onChanged: (v) => setState(() => daily = v),
            ),
          ],
          if (error.isNotEmpty)
            Text(error, style: const TextStyle(color: Colors.red)),
          FilledButton(
            onPressed: save,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              stage.hours == 0
                  ? 'Close enquiry'
                  : t == null
                  ? 'Save enquiry'
                  : 'Save reminder',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          if (t != null && t!.open && stage.hours > 0)
            OutlinedButton(
              onPressed: () {
                if (custom == null ||
                    custom == t?.due ||
                    !custom!.isAfter(DateTime.now())) {
                  custom = null;
                  hours ??= 24;
                }
                note.text = [
                  'Followed up',
                  if (note.text.trim().isNotEmpty) note.text.trim(),
                ].join(' · ');
                save();
              },
              child: const Text('Followed up · schedule next'),
            ),
          if (t != null && t!.open)
            TextButton(
              onPressed: () {
                setState(() => stage = Activity.done);
                save();
              },
              child: const Text('Mark done'),
            ),
          field(note, 'Activity note'),
          ExpansionTile(
            initiallyExpanded: widget.quote,
            title: const Text('Quotation'),
            children: [
              field(area, 'Area · sq ft', number: true),
              field(rate, 'Sheets · ₹ per sq ft', number: true),
              field(labour, 'Installation · ₹ per sq ft', number: true),
              if (value(area) > 0) ...[
                SelectableText(estimate),
                TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: estimate));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Estimate copied')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy estimate'),
                ),
              ] else
                const Text('Enter the area to calculate an estimate.'),
              const Text('Save above to keep your changes.'),
            ],
          ),
          if (t != null)
            ExpansionTile(
              title: const Text('History'),
              children: [
                for (final line in t!.history) ListTile(title: Text(line)),
              ],
            ),
        ],
      ),
    );
  }

  late final phone = TextEditingController(text: t?.phone),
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
