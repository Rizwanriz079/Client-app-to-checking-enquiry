part of 'main.dart';

extension _Ops on _AccountsState {
  Future<bool> product(CloudTeam t, [Data? p]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ProductPage(team: t, item: p),
      ),
    );
    if (saved == true) await t.load();
    if (mounted) redrawTeam();
    return saved == true;
  }

  Widget catalogue(CloudTeam t) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      section(context, Icons.roofing, 'Products & pricing'),
      if (t.manageProducts) ...[
        OutlinedButton.icon(
          icon: const Icon(Icons.upload_file),
          onPressed: busy ? null : () => importCatalogue(t),
          label: const Text('Import PDF or image'),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: busy
              ? null
              : () => run(() async {
                  await product(t);
                }),
          child: const Text('Add product'),
        ),
        const SizedBox(height: 16),
      ],
      for (final p in t.state['products'])
        Card(
          child: ListTile(
            title: Text("${p['name']} · ${p['colour']}"),
            subtitle: Text("${p['category']} · ₹${p['rate']}/sq ft"),
            onTap: t.manageProducts
                ? () => run(() async {
                    await product(t, p);
                  })
                : null,
            trailing:productPhotos(p).isEmpty?null:TextButton.icon(
              icon:const Icon(Icons.photo_library_outlined),label:Text('${productPhotos(p).length}'),
              onPressed:()=>showDialog<void>(context:context,builder:(ctx)=>AlertDialog(
                title:Text(p['name']),content:SizedBox(width:450,child:Gallery(productPhotos(p),t)),
                actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close'))]))),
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
        ),
    ],
  );
  Widget operations(CloudTeam t) {
    final leads = reportLeads(t, reportPeriod);
    final ids = leads.map((t) => t.id).toSet();
    final rows = t.activeRows.where((r) => ids.contains(r['id'])).toList();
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
        if (!t.admin) ...[
          LeadCategoryReport(leads),
          ExpansionTile(
            title: const Text('Sales performance'),
            subtitle: const Text('Confirmed or later / assigned leads'),
            children: [
              for (final u in staff)
                Builder(
                  builder: (_) {
                    final all = rows
                        .where((v) => v['_owner'] == u['id'])
                        .length;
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
        ],
        if (t.billing)
          Builder(
            builder: (_) {
              final balances = <Data, double>{};
              for (final r in orders) {
                if (r['_agreed'] is! num) continue;
                final paid = (t.state['payments'] as List)
                    .where((p) => p['lead_id'] == r['id'])
                    .fold<double>(0, (v, p) => v + (p['amount'] as num));
                final due = (r['_agreed'] as num).toDouble() - paid;
                if (due > 0) balances[r] = due;
              }
              return ExpansionTile(
                title: const Text('Payments due'),
                subtitle: Text(
                  '${rupees(balances.values.fold<double>(0, (a, b) => a + b))} · Agreed amounts only',
                ),
                children: [
                  for (final e in balances.entries)
                    ListTile(
                      title: Text(e.key['name']),
                      trailing: Text(rupees(e.value)),
                    ),
                ],
              );
            },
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
                        if (amount == null || !validDecimal(box.text) || amount <= 0) {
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
      ],
    );
  }
}

class LeadCategoryReport extends StatelessWidget {
  final List<Task> leads;
  const LeadCategoryReport(this.leads, {super.key});
  @override
  Widget build(BuildContext context) => ExpansionTile(
    title: const Text('Lead category report'),
    subtitle: Text('${leads.length} visible enquiries'),
    children: [
      for (final group in <String?>['A', 'B', null])
        Builder(
          builder: (_) {
            final list = leads.where((r) => r.category == group).toList();
            return ExpansionTile(
              title: Text(
                '${group == null ? "Unclassified" : "Category $group"} · ${list.length}',
              ),
              subtitle: Text(
                [
                  for (final h in Heat.values)
                    '${h.label} ${list.where((r) => r.heat == h).length}',
                  'Unrated ${list.where((r) => r.heat == null).length}',
                ].join(' · '),
              ),
              children: [
                for (final r in list)
                  ListTile(
                    title: Text(r.name),
                    subtitle: Text(
                      '${r.categoryLabel} · ${r.heat?.label ?? "Unrated"}',
                    ),
                  ),
              ],
            );
          },
        ),
    ],
  );
}


