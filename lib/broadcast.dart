part of 'main.dart';

Map<String, Task> audience(
  List<Task> tasks,
  String source,
  String heat,
  String query, {
  bool businessesOnly = false,
}) {
  final out = <String, Task>{}, blocked = <String>{};
  for (final t in tasks) {
    final n = whatsappPhone(t.phone);
    if (n == null) continue;
    if (t.extras['waConsent'] != true || t.extras['waNumber'] != n) {
      blocked.add(n);
      continue;
    }
    if (source != 'All' &&
        source != t.source &&
        source != 'Category ${t.category}')
      continue;
    if (heat != 'All' && heat != t.heat?.label) continue;
    if (businessesOnly && t.extras['b2b'] != true && t.source != 'B2B')
      continue;
    if (!'${t.name} $n ${t.extras["businessName"] ?? ""}'
        .toLowerCase()
        .contains(query.trim().toLowerCase()))
      continue;
    out[n] = t;
  }
  blocked.forEach(out.remove);
  return out;
}

class BroadcastPage extends StatefulWidget {
  final CloudTeam team;
  const BroadcastPage(this.team, {super.key});
  @override
  State<BroadcastPage> createState() => _BroadcastState();
}

class _BroadcastState extends State<BroadcastPage> {
  String source = 'All', heat = 'All', q = '', status = '';
  bool biz = false, busy = false;
  final selected = <String>{};
  List messages = [];
  Data? msg;
  String? campaign;
  @override
  void initState() {
    super.initState();
    run('templates');
  }

  Future<void> run(String action) async {
    if (busy || !widget.team.admin) return;
    setState(() {
      busy = true;
      status = '';
    });
    try {
      final result = (await widget.team.db.functions.invoke(
        'whatsapp-broadcast',
        body: {
          'action': action,
          if (action == 'queue') ...{
            'targets': [
              for (final n in selected) {'id': contacts[n]!.id, 'phone': n},
            ],
            'template': msg,
          },
          if (action == 'status') 'campaign': campaign,
        },
      )).data;
      if (action == 'templates') {
        messages = result['templates'] as List;
        if (messages.isEmpty) status = 'No approved templates available.';
      }
      if (action == 'queue') {
        campaign = result['campaign'] as String;
        status = 'Queued ${result["count"]}';
        selected.clear();
      }
      if (action == 'status') status = result['status'] as String;
    } catch (e) {
      status = action == 'queue'
          ? 'Delivery unconfirmed. Check the campaign before retrying.'
          : e is sb.FunctionException && e.status == 404
              ? 'Broadcast is not set up. Connect the WhatsApp Business service and deploy whatsapp-broadcast.'
              : 'Cannot load the broadcast service. Check your connection and retry.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Map<String, Task> get contacts =>
      audience(widget.team.leads, source, heat, q, businessesOnly: biz);
  void filter(VoidCallback f) => setState(() {
    selected.clear();
    f();
  });
  @override
  Widget build(BuildContext context) {
    final people = contacts.entries.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('WhatsApp broadcast')),
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: busy,
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: people.length + 1,
            itemBuilder: (_, i) {
              if (i > 0) {
                final p = people[i - 1];
                return CheckboxListTile(
                  title: Text(p.value.name),
                  subtitle: Text(p.key),
                  value: selected.contains(p.key),
                  onChanged: (v) => setState(() {
                    if (v != true) {
                      selected.remove(p.key);
                    } else if (selected.length < 2000) {
                      selected.add(p.key);
                    }
                  }),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Only contacts with recorded consent are listed. Select up to 2,000.',
                  ),
                  if (busy) const LinearProgressIndicator(),
                  if (status.isNotEmpty) Text(status),
                  if (messages.isEmpty)
                    TextButton(
                      onPressed: () => run('templates'),
                      child: const Text('Reload templates'),
                    ),
                  for (final m in messages)
                    ListTile(
                      title: Text(m['name']),
                      subtitle: Text(m['body']),
                      selected: msg == m,
                      onTap: () => setState(() => msg = m),
                    ),
                  TextField(
                    decoration: const InputDecoration(
                      labelText: 'Name, company or phone',
                    ),
                    onChanged: (v) => filter(() => q = v),
                  ),
                  Wrap(
                    spacing: 12,
                    children: [
                      DropdownButton<String>(
                        value: source,
                        items: [
                          for (final s in [
                            'All',
                            'Category A',
                            'Category B',
                            ...groups.keys,
                          ])
                            DropdownMenuItem(value: s, child: Text(s)),
                        ],
                        onChanged: (v) => filter(() => source = v!),
                      ),
                      DropdownButton<String>(
                        value: heat,
                        items: [
                          for (final s in ['All', 'Hot', 'Warm', 'Cold'])
                            DropdownMenuItem(value: s, child: Text(s)),
                        ],
                        onChanged: (v) => filter(() => heat = v!),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    title: const Text('B2B only'),
                    value: biz,
                    onChanged: (v) => filter(() => biz = v),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      if (selected.isEmpty) {
                        selected.addAll(people.take(2000).map((e) => e.key));
                      } else {
                        selected.clear();
                      }
                    }),
                    child: Text(
                      selected.isEmpty
                          ? 'Select up to 2,000 of ${people.length}'
                          : 'Clear selection',
                    ),
                  ),
                  FilledButton(
                    onPressed: selected.isEmpty || msg == null
                        ? null
                        : () async {
                            if (await showDialog<bool>(
                                      context: context,
                                      builder: (c) => AlertDialog(
                                        title: Text(
                                          'Send to ${selected.length} contacts?',
                                        ),
                                        content: SingleChildScrollView(
                                          child: Text(msg!['body']),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(c),
                                            child: const Text('Cancel'),
                                          ),
                                          FilledButton(
                                            onPressed: () =>
                                                Navigator.pop(c, true),
                                            child: const Text('Send'),
                                          ),
                                        ],
                                      ),
                                    ) ==
                                    true &&
                                mounted)
                              await run('queue');
                          },
                    child: Text('Review (${selected.length})'),
                  ),
                  if (campaign != null)
                    TextButton(
                      onPressed: () => run('status'),
                      child: const Text('Check status'),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

