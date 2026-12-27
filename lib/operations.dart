part of 'main.dart';

extension _Ops on _AccountsState {
  Future<void> product(CloudTeam t, [Data? p]) async {
    final inputs = {
      for (final k in [
        'name',
        'category',
        'colour',
        'rate',
        'labour',
        'size',
        'coverage',
      ])
        k: TextEditingController(text: p?[k]?.toString() ?? ''),
    };
    String? photo = p?['photo'];
    bool waiting = false;
    String issue = '';
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: const Text('Roofing product'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final pair in const {
                  'name': 'Name',
                  'category': 'Roof category',
                  'colour': 'Colour',
                  'rate': 'Sheets ₹ / sq ft',
                  'labour': 'Labour ₹ / sq ft',
                  'size': 'Sheet size · sq ft',
                  'coverage': 'Coverage · sq ft',
                }.entries)
                  TextField(
                    controller: inputs[pair.key],
                    decoration: InputDecoration(labelText: pair.value),
                  ),
                TextButton(
                  onPressed: waiting
                      ? null
                      : () async {
                          update(() => waiting = true);
                          try {
                            photo = await t.upload('catalogue') ?? photo;
                          } catch (e) {
                            issue = e.toString();
                          } finally {
                            if (ctx.mounted) update(() => waiting = false);
                          }
                        },
                  child: Text(photo == null ? 'Add photo' : 'Change photo'),
                ),
                Text(issue, style: const TextStyle(color: Colors.red)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: waiting ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: waiting
                  ? null
                  : () async {
                      update(() => waiting = true);
                      try {
                        final data = {
                          for (final e in inputs.entries)
                            e.key: e.value.text.trim(),
                        };
                        if (data.values.contains('')) {
                          throw Exception('Complete the fields');
                        }
                        await t.call('product', {
                          ...data,
                          'photo': photo,
                          'id': p?['id'],
                        });
                        await t.load();
                        if (ctx.mounted) Navigator.pop(ctx);
                      } catch (e) {
                        if (ctx.mounted) {
                          update(() {
                            issue = e.toString();
                            waiting = false;
                          });
                        }
                      }
                    },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (mounted) redrawTeam();
  }

  Widget operations(CloudTeam t) {
    final rows = List<Data>.from(t.state['tasks']);
    final staff = List<Data>.from(t.state['users']);
    final orders = rows
        .where(
          (r) =>
              ['confirmed', 'roofing', 'quality', 'done'].contains(r['stage']),
        )
        .toList();
    String owner(int id) =>
        staff.where((s) => s['id'] == id).firstOrNull?['name'] ??
        'Employee #$id';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text("${t.state['department'] ?? ''} · ${t.state['email']}"),
        ExpansionTile(
          title: const Text('Roofing catalogue'),
          initiallyExpanded: t.state['products'].isEmpty,
          children: [
            if (t.manageProducts)
              OutlinedButton(
                onPressed: () => product(t),
                child: const Text('Add product'),
              ),
            for (final p in t.state['products'])
              ListTile(
                title: Text("${p['name']} · ${p['colour']}"),
                subtitle: Text("${p['category']} · ₹${p['rate']}/sq ft"),
                onTap: t.manageProducts ? () => product(t, p) : null,
                leading: p['photo'] == null
                    ? null
                    : FutureBuilder<String>(
                        future: t.mediaLink(p['photo']),
                        builder: (_, s) => s.hasData
                            ? Image.network(
                                s.data!,
                                width: 48,
                                height: 48,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    const Icon(Icons.broken_image),
                              )
                            : const Icon(Icons.photo_outlined),
                      ),
              ),
          ],
        ),
        ExpansionTile(
          title: const Text('Sales performance'),
          subtitle: const Text('Confirmed or later / assigned leads'),
          children: [
            for (final u in staff)
              Builder(
                builder: (_) {
                  final all = rows.where((v) => v['_owner'] == u['id']).length;
                  final won = orders
                      .where((v) => v['_owner'] == u['id'])
                      .length;
                  return ListTile(
                    title: Text(u['name']),
                    subtitle: LinearProgressIndicator(
                      value: all == 0 ? 0 : won / all,
                    ),
                    trailing: Text('$won / $all'),
                  );
                },
              ),
          ],
        ),
        if (t.state['profile']['commission'] != null && t.can('finance'))
          ExpansionTile(
            title: const Text('Freelancer commission'),
            subtitle: const Text('Estimated on agreed value · confirmed jobs'),
            children: [
              for (final r in orders)
                if (r['_pct'] != null)
                  ListTile(
                    title: Text("${r['extras']['referrer']} · ${r['name']}"),
                    subtitle: Text("${r['_pct']}%"),
                    trailing: Text(
                      r['_agreed'] == null
                          ? 'Set value'
                          : rupees(r['_agreed'] * r['_pct'] / 100),
                    ),
                  ),
            ],
          ),
        ExpansionTile(
          title: const Text('Assignments & site updates'),
          children: [
            for (final r in rows)
              ExpansionTile(
                title: Text(r['name']),
                subtitle: Text(owner(r['_owner'])),
                children: [
                  if (t.can('assign'))
                    DropdownButtonFormField<int>(
                      key: ValueKey(r['_rev']),
                      decoration: const InputDecoration(
                        labelText: 'Assign lead',
                      ),
                      items: [
                        for (final u in staff)
                          if (u['active'] == 1)
                            DropdownMenuItem(
                              value: u['id'] as int,
                              child: Text(u['name']),
                            ),
                      ],
                      onChanged: (v) => run(() async {
                        await t.call('assign', {
                          'id': r['id'],
                          '_rev': r['_rev'],
                          'employee': v,
                        });
                        await t.load();
                      }),
                    ),
                  if (t.can('edit'))
                    TextButton.icon(
                      onPressed: () => run(() async {
                        final path = await t.upload("${r['id']}");
                        if (path != null) {
                          await t.call('media', {'id': r['id'], 'path': path});
                          await t.load();
                        }
                      }),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('Add site photo / MP4'),
                    ),
                  for (final m in t.state['media'])
                    if (m['lead_id'] == r['id'])
                      ListTile(
                        leading: Icon(
                          m['path'].endsWith('mp4') ? Icons.movie : Icons.photo,
                        ),
                        title: Text(
                          "${m['stage']} · ${owner(m['created_by'])}",
                        ),
                        subtitle: Text(
                          stamp(DateTime.parse(m['created_at']).toLocal()),
                        ),
                        onTap: () => run(() async {
                          await launchUrl(
                            Uri.parse(await t.mediaLink(m['path'])),
                          );
                        }),
                      ),
                  if (t.billing) ...[
                    Builder(
                      builder: (_) {
                        final paid = (t.state['payments'] as List)
                            .where((p) => p['lead_id'] == r['id'])
                            .fold<double>(
                              0,
                              (a, p) => a + (p['amount'] as num),
                            );
                        return Text(
                          "Paid ${rupees(paid)} · ${r['_agreed'] == null ? 'Add agreed value' : 'Balance ${rupees(r['_agreed'] - paid)}'}",
                        );
                      },
                    ),
                    for (final p in t.state['payments'])
                      if (p['lead_id'] == r['id'])
                        Text(
                          "${stamp(DateTime.parse(p['created_at']).toLocal())} · ₹${p['amount']}",
                        ),
                    field("amount${r['id']}", 'Payment amount ₹'),
                    TextButton(
                      onPressed: () => run(() async {
                        final box = fields["amount${r['id']}"]!;
                        final amount = double.tryParse(box.text);
                        if (amount == null || !amount.isFinite || amount <= 0) {
                          throw Exception('Enter a positive payment');
                        }
                        if (await showDialog<bool>(
                              context: context,
                              builder: (c) => AlertDialog(
                                title: Text(
                                  "Record ${rupees(amount)} for ${r['name']}?",
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(c, false),
                                    child: const Text('Cancel'),
                                  ),
                                  TextButton(
                                    onPressed: () => Navigator.pop(c, true),
                                    child: const Text('Confirm'),
                                  ),
                                ],
                              ),
                            ) !=
                            true) {
                          return;
                        }
                        await t.call('payment', {
                          'id': r['id'],
                          'receipt': receipt(),
                          'amount': amount,
                        });
                        box.clear();
                        await t.load();
                      }),
                      child: const Text('Record payment'),
                    ),
                  ],
                ],
              ),
          ],
        ),
        const Text('Pipeline', style: heading),
      ],
    );
  }
}
