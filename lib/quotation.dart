part of 'main.dart';

String? whatsappPhone(String input) {
  final raw = input.replaceAll(RegExp(r'[\s()-]'), '');
  if (RegExp(r'^[6-9]\d{9}$').hasMatch(raw)) return '91$raw';
  if (RegExp(r'^\+?91[6-9]\d{9}$').hasMatch(raw)) {
    return raw.replaceFirst('+', '');
  }
  if (raw.startsWith('+91')) return null;
  if (RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(raw)) return raw.substring(1);
  return null;
}

String plain(double n) =>
    n.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
double rounded(double n) => (n * 100).round() / 100;

class Estimate {
  final Task client;
  const Estimate(this.client);
  String get area => rupees(client.area).substring(1);
  Map<String, dynamic> get x => client.extras;
  bool get detailed => x['detailed'] == true;
  double get size => (x['size'] ?? 6).toDouble();
  double get cover => (x['cover'] ?? 5.2).toDouble();
  int get count => cover <= 0
      ? 0
      : ((client.area * 100).round() + (cover * 100).round() - 1) ~/
            (cover * 100).round();
  double get unit => rounded(size * client.rate);
  double get sheets =>
      detailed ? rounded(count * unit) : rounded(client.area * client.rate);
  String get company => x['company'] ?? 'Ashcrest Roofing';
  String get date => x['date'] ?? fullDay(DateTime.now());
  String get note => x['note'] ?? '';
  String get freight =>
      '${rupees((x["min"] ?? 0).toDouble())} – ${rupees((x["max"] ?? 0).toDouble())}';
  String get range =>
      '${rupees(sheets + work + (x["min"] ?? 0))} – ${rupees(sheets + work + (x["max"] ?? 0))}';

  int get scope => scopeOf(x['scope'] ?? 3);
  Data get design => Data.from(x['design'] ?? {});
  double get fabricationRate => scope == 3
      ? double.tryParse('${x['fabrication'] ?? design['fabrication']}') ?? 0
      : 0;
  double get work =>
      scope == 1 ? 0 : rounded(client.area * (client.labour + fabricationRate));
  String get total => rupees(sheets + work);
  String get ref => 'RG-${client.id.toString().padLeft(4, "0")}';
  String get productLine =>
      (x['product'] ?? '') == '' ? '' : 'Product: ${x["product"]}\n';
  String get message {
    if (!x.containsKey('scope')) return legacyMessage;
    final rates = design['rates'] != false;
    return [
      "*${design['title'] ?? 'QUOTATION'} — $company*",
      '$ref · $date',
      design['intro'] ?? '',
      'Customer: ${client.name}',
      if ((x['businessName'] ?? '') != '') "Business: ${x['businessName']}",
      if (client.location.isNotEmpty) 'Location: ${client.location}',
      if (productLine.isNotEmpty) productLine.trim(),
      "${design['label'] ?? scopes[scope - 1]} · $area sq ft",
      if (detailed)
        '$count sheets · ${plain(size)} sq ft · coverage ${plain(cover)} sq ft',
      if (rates)
        'Sheet rate: ${rupees(client.rate)}/sq ft' +
            (detailed ? ' · ${rupees(unit)}/sheet' : ''),
      'Roofing sheets: ${rupees(sheets)}',
      if (scope >= 2)
        'Installation: ${rates ? "${rupees(client.labour)}/sq ft · " : ""}${rupees(rounded(client.area * client.labour))}',
      if (scope == 3)
        'Fabrication: ${rates ? "${rupees(fabricationRate)}/sq ft · " : ""}${rupees(rounded(client.area * fabricationRate))}',
      if (detailed) 'Transport estimate: $freight',
      '*Estimated total: ${detailed ? range : total}*',
      if (detailed) 'Exact transport cost will be confirmed at dispatch.',
      design['terms'] ?? '',
      note,
      design['closing'] ?? '',
      company,
    ].where((line) => line.toString().isNotEmpty).join('\n');
  }

  String get legacyMessage => detailed
      ? '''*QUOTATION — $company*
$ref  ·  $date

Customer: ${client.name}
Location: ${client.location}
${productLine}Project area: $area sq ft
Sheet size: ${plain(size)} sq ft
Coverage: ${plain(cover)} sq ft per sheet
Sheets required: $count
Rate: ${rupees(client.rate)}/sq ft · ${rupees(unit)}/sheet

Roofing sheets: $count × ${rupees(unit)} = ${rupees(sheets)}
Fabrication with frame & installation: $area × ${rupees(client.labour)} = ${rupees(work)}
Transport estimate: $freight

*Estimated total: $range*

Exact transport cost will be confirmed at dispatch.
$note

Regards,
$company'''
      : '''Hi ${client.name},

Thank you for your enquiry${client.location.isEmpty ? '' : ' for ${client.location}'}.

*$company • Roofing estimate $ref*
$date
${productLine}Area: $area sq ft

*Option 1 • Sheets only*
$area sq ft × ${rupees(client.rate)} = *${rupees(sheets)}*

*Option 2 • Sheets + installation*
Sheets: ${rupees(sheets)}
Fabrication & installation: $area sq ft × ${rupees(client.labour)} = ${rupees(work)}
*Total: $total*

Steel and structural materials are excluded. Colour does not affect the rate. Final pricing depends on exact site measurements.

Which option would you prefer? We can show you colour samples or schedule a site visit.
$note

Regards,
$company''';
  Uri? get link {
    final phone = whatsappPhone(client.phone);
    return phone == null
        ? null
        : Uri.parse(
            'https://wa.me/$phone?text=${Uri.encodeComponent(message)}',
          );
  }
}

class Quotation extends StatefulWidget {
  final CloudTeam? team;
  final Task client;
  final String brand;
  final int quoteHours;
  final Future<bool> Function(Task) save;
  final Future<bool> Function(Uri)? openChat;
  const Quotation({
    super.key,
    required this.client,
    required this.save,
    this.openChat,
    this.team,
    this.brand = 'Ashcrest Roofing',
    this.quoteHours = 24,
  });
  @override
  State<Quotation> createState() => _QuotationState();
}

class _QuotationState extends State<Quotation> {
  late Task current = widget.client;
  late final phone = TextEditingController(text: localNumber(current.phone));
  late final area = TextEditingController(
    text: current.area > 0 ? plain(current.area) : '',
  );
  late final sheets = TextEditingController(text: plain(current.rate));
  late final work = TextEditingController(text: plain(current.labour));
  Data get config => widget.team?.config ?? {};
  late int scope = scopeOf(
    current.extras['scope'] ??
        (current.extras.containsKey('detailed') ? 3 : config['default']),
  );
  late Data design = Data.from(
    current.extras['design'] ?? designFor(config, scope),
  );
  late final fab = field('fabrication', '0');
  void applyRates() {
    for (final item in [
      ('sheets', sheets),
      ('install', work),
      ('fabrication', fab),
    ]) {
      final raw = design[item.$1]?.toString() ?? '';
      if (raw.isNotEmpty) item.$2.text = raw;
    }
  }

  @override
  void initState() {
    super.initState();
    if (!current.extras.containsKey('detailed')) applyRates();
  }

  late bool detailed = current.extras['detailed'] == true;
  TextEditingController field(String key, String fallback) =>
      TextEditingController(text: current.extras[key]?.toString() ?? fallback);
  late final size = field('size', '6'),
      cover = field('cover', '5.2'),
      low = field('min', '0'),
      high = field('max', '0'),
      note = field('note', ''),
      company = field('company', widget.brand);
  late String product = current.extras['product'] ?? '';
  late String date = current.extras['date'] ?? fullDay(DateTime.now());
  final scroll = ScrollController();
  int step = 0;
  bool busy = false, opened = false;
  String error = '';
  @override
  void dispose() {
    for (final c in [
      phone,
      area,
      sheets,
      work,
      size,
      cover,
      low,
      high,
      company,
      note,
    ]) {
      c.dispose();
    }
    fab.dispose();
    scroll.dispose();
    super.dispose();
  }

  double number(TextEditingController c) {
    final s = c.text.trim();
    if (!RegExp(r'^(?:\d+|\d{1,3}(?:,\d{2})*,\d{3})(?:\.\d{1,2})?$')
        .hasMatch(s)) {
      return 0;
    }
    final n = double.tryParse(s.replaceAll(',', '')) ?? 0;
    return n > 0 && n <= 99999999 ? n : 0;
  }

  Task get draft => Task(
    current.id,
    current.name,
    current.site,
    current.stage,
    current.due,
    current.repeat,
    current.history,
    phone: phone.text.trim(),
    extras: {
      ...current.extras,
      'scope': scope,
      'design': design,
      'fabrication': scope == 3 ? number(fab) : 0,
      if (whatsappPhone(phone.text) != current.extras['waNumber'])
        'waConsent': false,
      'date': date,
      'product': product,
      'detailed': detailed,
      'company': company.text.trim(),
      'size': number(size),
      'cover': number(cover),
      'min': number(low),
      'max': number(high),
      'note': note.text.trim(),
    },
    heat: current.heat,
    received: current.enquiryDate,
    followed: current.followed,
    project: current.project,
    area: number(area),
    rate: number(sheets),
    labour: number(work),
  );
  bool get valid =>
      company.text.trim().isNotEmpty &&
      (!detailed ||
          (number(cover) > 0 &&
              number(size) >= number(cover) &&
              [low, high].every(
                (c) =>
                    number(c) > 0 ||
                    RegExp(r'^0([.]0{1,2})?$').hasMatch(c.text.trim()),
              ) &&
              number(high) >= number(low))) &&
      [area, sheets, if (scope >= 2) work].every((c) => number(c) > 0) &&
      (scope != 3 ||
          number(fab) > 0 ||
          RegExp(r'^0([.]0{1,2})?$').hasMatch(fab.text.trim()));
  void page(int n) {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      step = n;
      error = '';
    });
  }

  bool validate() {
    if (!valid) {
      setState(
        () => error = 'Check company, area and rates. Coverage must fit the sheet and transport must be low to high.',
      );
      return false;
    }
    if (!tenDigits(phone.text) || whatsappPhone(phone.text) == null) {
      setState(
        () => error =
            'Enter a 10-digit WhatsApp mobile number starting with 6, 7, 8 or 9.',
      );
      return false;
    }
    return true;
  }

  Future<bool> save(Task t) async {
    setState(() => busy = true);
    final ok = await widget.save(t);
    if (!mounted) return false;
    setState(() {
      busy = false;
      if (ok) {
        current = t;
      } else {
        error = 'Could not save. Please try again.';
      }
    });
    return ok;
  }

  Future<void> shareDocument() async {
    final quote = draft;
    if (!await save(quote) || !mounted) return;
    setState(() { busy = true; error = ''; });
    try {
      final pages = QuotePage.layout(Estimate(quote).message, design['style'] == 'modern');
      final ok = await exportPages(await quoteFile(pages));
      if (mounted) setState(() {
        opened = ok;
        if (!ok) error = 'PDF sharing is unavailable on this device.';
      });
    } catch (_) {
      if (mounted) setState(() => error = 'Could not share the PDF. Try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> launch() async {
    final link = Estimate(draft).link;
    if (link == null) {
      page(0);
      setState(() => error = 'Add the customer’s WhatsApp number first.');
      return;
    }
    if (!await save(draft) || !mounted) return;
    setState(() => busy = true);
    bool ok = false;
    try {
      ok =
          await (widget.openChat?.call(link) ??
              launchUrl(link, mode: LaunchMode.externalApplication));
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      busy = false;
      opened = ok;
      error = ok ? '' : 'Could not open WhatsApp. Copy the message and paste it in the customer’s chat.';
    });
  }

  Future<void> mark() async {
    final t = draft;
    final active = t.open && !t.job;
    final saved = t.update(
      active ? Activity.quoted : t.stage,
      DateTime.now(),
      at: active
          ? DateTime.now().add(Duration(hours: widget.quoteHours))
          : t.due,
      note:
          design['pdf'] == true
            ? 'PDF shared via WhatsApp (confirmed manually)\n${Estimate(t).message}'
            : 'WhatsApp sent · +${whatsappPhone(t.phone)}\n${Estimate(t).message}',
    );
    if (await save(saved) && mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            active
                ? 'Marked sent · Follow-up in ${widget.quoteHours} hours'
                : 'Sent estimate recorded',
          ),
        ),
      );
    }
  }

  Widget line(String title, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: const TextStyle(color: Color(0xff49635e))),
        ),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    ),
  );
  Widget input(String label, TextEditingController c, {bool mobile = false}) =>
      TextField(
        controller: c,
        onChanged: (_) => setState(() {
          error = '';
          opened = false;
        }),
        inputFormatters: mobile ? phoneInputs : decimalInputs,
        keyboardType: mobile
            ? TextInputType.phone
            : const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: const Color(0xfff8faf9),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          counterText:mobile ? '${c.text.length}/10':null,
          errorText:mobile && !tenDigits(c.text)?phoneHint:null,
          prefixIcon: mobile ? const Icon(Icons.phone_outlined) : null,
        ),
      );
  @override
  Widget build(BuildContext context) {
    final e = Estimate(draft);
    final t = e.client;
    final recipient = whatsappPhone(t.phone);
    final asPdf = design['pdf'] == true;
    final label = [
      'Edit quotation',
      'Quotation preview',
      asPdf ? 'Share quotation PDF' : 'WhatsApp message',
    ][step];
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        leading: BackButton(
          onPressed: busy
              ? null
              : () {
                  if (step == 0) {
                    Navigator.pop(context);
                  } else {
                    page(step - 1);
                  }
                },
        ),
        title: Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 17),
        ),
        actions: [
          if (step == 0)
            TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (validate() && await save(draft) && context.mounted) {
                        Navigator.pop(context);
                      }
                    },
              child: const Text('Save draft'),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            controller: scroll,
            scrollCacheExtent: const rendering.ScrollCacheExtent.pixels(900),
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 22),
            children: [
              if (step == 1)
                Container(
                  height: 116,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(19),
                    image: const DecorationImage(
                      image: AssetImage('assets/kerala.png'),
                      fit: BoxFit.cover,
                      alignment: Alignment(0, .44),
                    ),
                  ),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.roofing, color: lookOf(context).main),
                          Text(
                            ' Quote',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        e.ref,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: lookOf(context).soft,
                  child: Text(t.name.characters.first.toUpperCase()),
                ),
                title: Text(
                  t.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 17,
                  ),
                ),
                subtitle: Text(
                  step == 2
                      ? (recipient == null
                            ? 'Phone number missing'
                            : '+$recipient')
                      : t.location,
                ),
                trailing: step == 1
                    ? Text(
                        '${e.area} sq ft',
                        style: TextStyle(
                          color: lookOf(context).main,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : null,
              ),
              if (step == 0) ...[
                DropdownButtonFormField<int>(
                  initialValue: scope,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Quotation package',
                  ),
                  items: [
                    for (var i = 1; i <= 3; i++)
                      DropdownMenuItem(
                        value: i,
                        child: Text(
                          i == scope
                              ? design['label']
                              : designFor(config, i)['label'],
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null)
                      setState(() {
                        scope = v;
                        design = designFor(config, v);
                        applyRates();
                        opened = false;
                      });
                  },
                ),
                const SizedBox(height: 16),
                section(context, Icons.receipt_long_outlined, 'Estimate type'),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final mode in [false, true])
                      ChoiceChip(
                        label: Text(mode ? 'Sheet package' : 'Simple'),
                        selected: mode == detailed,
                        onSelected: (_) => setState(() {
                          detailed = mode;
                          opened = false;
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (widget.team?.voice ?? true)
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Say area, rate, labour, size, coverage, minimum and maximum',
                        ),
                      ),
                      Mic(
                        team: widget.team,
                        onText: (v) => setState(() {
                          final parsed = spokenFields(v);
                          fillSpoken(v, {
                            'phone': phone,
                            'area': area,
                            'rate': sheets,
                            'labour': work,
                            'fabrication': fab,
                            'size': size,
                            'cover': cover,
                            'min': low,
                            'max': high,
                            'note': note,
                          });
                          if (parsed.keys.any(
                            ['size', 'cover', 'min', 'max'].contains,
                          )) {
                            detailed = true;
                          }
                          opened = false;
                        }),
                      ),
                    ],
                  ),
                if (widget.team != null) ...[
                  section(context, Icons.roofing, 'Roofing product'),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Apply catalogue rates',
                    ),
                    items: [
                      for (final p in widget.team!.state['products'])
                        DropdownMenuItem<String>(
                          value: p['id'],
                          child: Text(
                            "${p['name']} · ${p['colour']} · ₹${p['rate']}",
                          ),
                        ),
                    ],
                    onChanged: (id) => setState(() {
                      final p = widget.team!.state['products'].firstWhere(
                        (v) => v['id'] == id,
                      );
                      product =
                          "${p['name']} · ${p['category']} · ${p['colour']}";
                      sheets.text = p['rate'].toString();
                      work.text = p['labour'].toString();
                      size.text = p['size'].toString();
                      cover.text = p['coverage'].toString();
                      opened = false;
                    }),
                  ),
                ],
                if (product.isNotEmpty) Text(product),
                const SizedBox(height: 14),
                input('WhatsApp number', phone, mobile: true),
                const SizedBox(height: 6),
                const Text(
                  'Enter 10 digits. India (+91) is added automatically.',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 20),
                section(context, Icons.straighten, 'Area & rates'),
                input('Roof area · sq ft', area),
                const SizedBox(height: 16),
                input('Sheets · ₹/sq ft', sheets),
                if (scope >= 2) ...[
                  const SizedBox(height: 14),
                  input('Installation · ₹/sq ft', work),
                ],
                if (scope == 3) ...[
                  const SizedBox(height: 14),
                  input('Fabrication · ₹/sq ft', fab),
                ],
                if (detailed) ...[
                  for (final item in [
                    ('Sheet size · sq ft', size),
                    ('Coverage per sheet · sq ft', cover),
                    ('Transport minimum · ₹', low),
                    ('Transport maximum · ₹', high),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: input(item.$1, item.$2),
                    ),
                ],
                ListTile(
                  title: Text(date),
                  leading: const Icon(Icons.event),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (mounted && d != null) {
                      setState(() {
                        date = fullDay(d);
                        opened = false;
                      });
                    }
                  },
                ),
                for (final pair in [
                  ('Company', company),
                  ('Note for customer', note),
                ])
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: TextField(
                      controller: pair.$2,
                      maxLines: null,
                      decoration: InputDecoration(labelText: pair.$1),
                      onChanged: (_) => setState(() => opened = false),
                    ),
                  ),
                const SizedBox(height: 24),
                const Text(
                  'Estimated cost',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                ),
              ],
              if (step != 2 && valid) ...[
                if (step == 1)
                  PdfChoice(e.message, design, () => setState(() {}))
                else
                  SelectableText(e.message.replaceAll('*', '')),
              ],
              if (step == 2 && asPdf) ...[
                Text(kIsWeb ? 'Download the PDF and attach it in WhatsApp.' :
                  'Choose WhatsApp in the share menu, then select the customer.'),
                const SizedBox(height: 12),
                Text(t.name, style: heading),
                for (final p in QuotePage.layout(e.message, design['style'] == 'modern'))
                  AspectRatio(aspectRatio: 595 / 842, child: FittedBox(
                    child: CustomPaint(size: const Size(595, 842), painter: p))),
              ] else if (step == 2) ...[
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xffe6f6ed),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: SelectableText(
                    e.message,
                    style: const TextStyle(fontSize: 15, height: 1.3),
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: e.message));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Message copied')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy message'),
                ),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (error.isNotEmpty)
                    Text(error, style: const TextStyle(color: Colors.red)),
                  if (step == 2)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Text(
                        opened
                            ? 'Only confirm if you tapped Send in WhatsApp.'
                            : asPdf ? 'Check the document and recipient before sending.' : 'Review the number and tap Send in WhatsApp.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: step == 2
                          ? const Color(0xff08794b)
                          : lookOf(context).main,
                      minimumSize: const Size(double.infinity, 54),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    onPressed: busy
                        ? null
                        : () {
                            if (opened && step == 2) {
                              mark();
                            } else if (step == 2 && asPdf) {
                              shareDocument();
                            } else if (step == 2) {
                              launch();
                            } else if (validate()) {
                              page(step + 1);
                            }
                          },
                    icon: Icon(
                      opened && step == 2
                          ? Icons.check
                          : step == 0
                          ? Icons.visibility_outlined
                          : Icons.chat_outlined,
                    ),
                    label: Text(
                      opened && step == 2
                          ? 'I sent it · Mark as sent'
                          : [
                              'Preview quotation',
                              asPdf ? 'Review PDF' : 'Review WhatsApp message',
                              asPdf ? (kIsWeb ? 'Download PDF' : 'Share PDF') : 'Open WhatsApp',
                            ][step],
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (opened && step == 2)
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => setState(() => opened = false),
                      child: const Text('I didn’t send it'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

