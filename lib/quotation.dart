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
  double get sheets => rounded(client.area * client.rate);
  double get work => rounded(client.area * client.labour);
  String get total => rupees(sheets + work);
  String get ref => 'RG-${client.id.toString().padLeft(4, "0")}';
  String get message =>
      '''Hi ${client.name},

Thank you for your enquiry${client.location.isEmpty ? '' : ' for ${client.location}'}.

*Ridge • Roofing estimate $ref*
Area: $area sq ft

*Option 1 • Sheets only*
$area sq ft × ${rupees(client.rate)} = *${rupees(sheets)}*

*Option 2 • Sheets + installation*
Sheets: ${rupees(sheets)}
Fabrication & installation: $area sq ft × ${rupees(client.labour)} = ${rupees(work)}
*Total: $total*

Steel and structural materials are excluded. Colour does not affect the rate. Final pricing depends on exact site measurements.

Which option would you prefer? We can show you colour samples or schedule a site visit.''';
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
  final Task client;
  final Future<bool> Function(Task) save;
  final Future<bool> Function(Uri)? openChat;
  const Quotation({
    super.key,
    required this.client,
    required this.save,
    this.openChat,
  });
  @override
  State<Quotation> createState() => _QuotationState();
}

class _QuotationState extends State<Quotation> {
  late Task current = widget.client;
  late final phone = TextEditingController(text: current.phone);
  late final area = TextEditingController(
    text: current.area > 0 ? plain(current.area) : '',
  );
  late final sheets = TextEditingController(text: plain(current.rate));
  late final work = TextEditingController(text: plain(current.labour));
  final scroll = ScrollController();
  int step = 0;
  bool busy = false, opened = false;
  String error = '';
  @override
  void dispose() {
    for (final c in [phone, area, sheets, work]) {
      c.dispose();
    }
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
    heat: current.heat,
    project: current.project,
    area: number(area),
    rate: number(sheets),
    labour: number(work),
  );
  bool get valid => [area, sheets, work].every((c) => number(c) > 0);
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
        () => error =
            'Enter a positive area and rates with up to two decimal places.',
      );
      return false;
    }
    if (phone.text.trim().isNotEmpty && whatsappPhone(phone.text) == null) {
      setState(
        () => error =
            'Enter a 10-digit Indian mobile or use + and the country code.',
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
      at: active ? null : t.due,
      note:
          'WhatsApp sent · +${whatsappPhone(t.phone)}\n${Estimate(t).message}',
    );
    if (await save(saved) && mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            active
                ? 'Marked sent · Follow-up in 24 hours'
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
  Widget option(int n, Estimate e) {
    final full = n == 2;
    return Container(
      margin: const EdgeInsets.only(top: 13),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: full ? const Color(0xffe7f6f0) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: full ? const Color(0xffabdcd0) : const Color(0xffd9e3df),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'OPTION 0$n',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 11,
              letterSpacing: 1.5,
              color: teal,
            ),
          ),
          Text(
            full ? 'Sheets + installation' : 'Sheets only',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
          ),
          if (step == 1) ...[
            line('Sheets · ${rupees(e.client.rate)}/sq ft', rupees(e.sheets)),
            if (full)
              line('Labour · ${rupees(e.client.labour)}/sq ft', rupees(e.work)),
            const Divider(height: 14),
          ],
          Text(
            full ? e.total : rupees(e.sheets),
            style: const TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w900,
              color: teal,
            ),
          ),
          if (full && step == 1)
            const Text(
              'Includes fabrication. Steel and structural materials are excluded.',
              style: TextStyle(fontSize: 13),
            ),
        ],
      ),
    );
  }

  Widget input(String label, TextEditingController c, {bool mobile = false}) =>
      TextField(
        controller: c,
        onChanged: (_) => setState(() {
          error = '';
          opened = false;
        }),
        keyboardType: mobile
            ? TextInputType.phone
            : const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: const Color(0xfff8faf9),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          prefixIcon: mobile ? const Icon(Icons.phone_outlined) : null,
        ),
      );
  @override
  Widget build(BuildContext context) {
    final e = Estimate(draft);
    final t = e.client;
    final recipient = whatsappPhone(t.phone);
    final label = [
      'Edit quotation',
      'Quotation preview',
      'WhatsApp message',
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
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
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
      body: ListView(
        controller: scroll,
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
                  const Row(
                    children: [
                      Icon(Icons.roofing, color: teal),
                      Text(
                        ' Ridge',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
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
              backgroundColor: const Color(0xffdbf3e9),
              child: Text(t.name.characters.first.toUpperCase()),
            ),
            title: Text(
              t.name,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
            ),
            subtitle: Text(
              step == 2
                  ? (recipient == null ? 'Phone number missing' : '+$recipient')
                  : t.location,
            ),
            trailing: step == 1
                ? Text(
                    '${e.area} sq ft',
                    style: const TextStyle(
                      color: teal,
                      fontWeight: FontWeight.bold,
                    ),
                  )
                : null,
          ),
          if (step == 0) ...[
            const SizedBox(height: 12),
            input('WhatsApp number', phone, mobile: true),
            const SizedBox(height: 6),
            const Text(
              'India +91 by default. Include +country code elsewhere.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 20),
            input('Roof area · sq ft', area),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: input('Sheets · ₹/sq ft', sheets)),
                const SizedBox(width: 10),
                Expanded(child: input('Labour · ₹/sq ft', work)),
              ],
            ),
            const SizedBox(height: 24),
            const Text(
              'Estimated cost',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ],
          if (step != 2 && valid) ...[
            option(1, e),
            option(2, e),
            if (step == 1)
              const Padding(
                padding: EdgeInsets.only(top: 14),
                child: Text(
                  'All colours cost the same. We’ll confirm the final price after measuring your roof.',
                ),
              ),
          ],
          if (step == 2) ...[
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
      bottomNavigationBar: SafeArea(
        top: false,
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
                        : 'Review the number and tap Send in WhatsApp.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: step == 2 ? const Color(0xff08794b) : teal,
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
                          'Review WhatsApp message',
                          'Open WhatsApp',
                        ][step],
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (opened && step == 2)
                TextButton(
                  onPressed: busy ? null : () => setState(() => opened = false),
                  child: const Text('I didn’t send it'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
