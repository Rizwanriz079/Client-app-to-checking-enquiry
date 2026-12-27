part of 'main.dart';

typedef Data = Map<String, dynamic>;

class Team {
  final String url;
  String token = '';
  Data state = {};
  Team(this.url);
  bool can(String right) => state['rights'].contains(right);
  bool get admin => state['role'] == 'Super Admin';
  String get brand => state['profile']['company'];
  List<Task> get leads => [for (final row in state['tasks']) Task.read(row)];
  Future<Data> call(String path, [Data? body]) async {
    final uri = Uri.parse('$url/api/$path');
    if (uri.scheme != 'https' &&
        !(kIsWeb &&
            ['localhost', '127.0.0.1'].contains(uri.host) &&
            uri.scheme == 'http')) {
      throw Exception('Use your company HTTPS server');
    }
    final r = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            if (token.isNotEmpty) 'Authorization': 'Bearer $token',
          },
          body: jsonEncode(body ?? {}),
        )
        .timeout(const Duration(seconds: 15));
    final response = jsonDecode(utf8.decode(r.bodyBytes));
    if (r.statusCode != 200) {
      throw Exception(response['detail'] ?? 'Request failed');
    }
    return response;
  }

  Future<void> load() async {
    state = await call('state');
  }

  Future<void> save(Task t) async {
    final old = (state['tasks'] as List)
        .where((x) => x['id'] == t.id)
        .firstOrNull;
    final data = t.toJson();
    final saved = await call('save', {...data, '_rev': old?['_rev'] ?? 0});
    state['tasks'].removeWhere((x) => x['id'] == t.id);
    state['tasks'].insert(0, {
      ...data,
      '_rev': saved['rev'],
      '_owner': old?['_owner'] ?? state['uid'],
    });
  }
}

List<Task> sampleLeads() {
  final now = DateTime.now();
  return [
    Task(
      1,
      'Ramani',
      'Kanchipuram, Chennai',
      Activity.interested,
      now.subtract(const Duration(minutes: 15)),
      true,
      [],
      received: DateTime(2026, 12, 26),
      heat: Heat.hot,
      area: 400,
      rate: 80,
      extras: const {
        'date': '26 December 2026',
        'detailed': true,
        'size': 6,
        'cover': 5.2,
        'min': 800,
        'max': 1600,
        'note':
            'Please contact us with any questions or to confirm your order.',
      },
    ),
    Task(
      2,
      'Shashidhar',
      'Gundlupet, Ooty Road',
      Activity.quoted,
      now.add(const Duration(hours: 24)),
      true,
      [],
      project: 'Homestay',
      area: 2500,
      received: now,
      heat: Heat.warm,
    ),
    Task(
      3,
      'Demo villa',
      'Kochi',
      Activity.quality,
      now.add(const Duration(hours: 3)),
      false,
      [],
      received: now,
      extras: const {'source': 'Architect'},
    ),
  ];
}

class Accounts extends StatefulWidget {
  final Team? session;
  final String start;
  const Accounts({super.key, this.session, this.start = 'login'});
  @override
  State<Accounts> createState() => _AccountsState();
}

class _AccountsState extends State<Accounts> {
  Team? get team => widget.session;
  final fields = <String, TextEditingController>{};
  late String mode = team == null ? widget.start : 'dashboard';
  String error = '', role = 'Sales';
  bool busy = false, active = true;
  int? id;
  bool openCatalogue = true;
  bool quality = true, payments = false, voice = true;
  @override
  void initState() {
    super.initState();
    if (team == null) {
      fields['url'] = TextEditingController(
        text: const String.fromEnvironment(
          'SUPABASE_URL',
          defaultValue: 'https://snnczwraghdhwctuzcbd.supabase.co',
        ),
      );
      fields['key'] = TextEditingController(
        text: const String.fromEnvironment(
          'SUPABASE_PUBLISHABLE_KEY',
          defaultValue: 'sb_publishable_XnEbWXsuIzNkmtCGk55rMQ_Vs80MaEt',
        ),
      );
      SharedPreferencesAsync().getString('ridgeCloud').then((value) {
        if (mounted && value != null && fields['url']!.text.isEmpty) {
          final a = jsonDecode(value);
          fields['url']!.text = a[0];
          fields['key']!.text = a[1];
        }
      });
    }
  }

  Set<String> rights = {'view', 'create', 'edit'};
  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  void redrawTeam() => setState(() {});
  void select(String m, [Data? data]) {
    setState(() {
      mode = m;
      error = '';
      id = data?['id'];
      role = data?['role'] ?? 'Sales';
      active = data?['active'] != 0;
      rights = data?['rights'] == null
          ? {'view', 'create', 'edit'}
          : Set<String>.from(jsonDecode(data!['rights']));
      for (final k in fields.keys) {
        if (k != 'url' && k != 'key') {
          fields[k]!.text = data?[k]?.toString() ?? '';
        }
      }
      if (m == 'company') {
        voice = data?['voice'] ?? true;
        quality = data?['quality'] ?? true;
        payments = data?['payments'] ?? false;
      }
      for (final k in [
        'commission',
        'company',
        'address',
        'gst',
        'phone',
        'email',
        'department',
      ]) {
        if (data?[k] != null) {
          (fields[k] ??= TextEditingController()).text = data![k].toString();
        }
      }
    });
  }

  Widget field(String k, String label) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      key: ValueKey(k),
      controller: fields.putIfAbsent(
        k,
        () => TextEditingController(
          text: k == 'url'
              ? (kIsWeb
                    ? Uri.base.origin
                    : const String.fromEnvironment('RIDGE_API'))
              : '',
        ),
      ),
      autocorrect: false,
      obscureText: k == 'password',
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );
  Future<void> run(Future<void> Function() work) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await work();
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is http.ClientException
              ? 'Server unreachable. Check the address.'
              : e.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit() async {
    final d = {
      for (final entry in fields.entries)
        if (!['url', 'key', 'batch'].contains(entry.key))
          entry.key: entry.value.text,
      'voice': voice,
      'payments': payments,
      'quality': quality,
    };
    if (team == null) {
      final url = fields['url']!.text.trim().replaceFirst(RegExp(r'/+$'), '');
      final key = fields['key']!.text.trim();
      if (!RegExp(r'^https://[a-z0-9-]+[.]supabase[.]co$').hasMatch(url) ||
          !key.startsWith('sb_publishable_')) {
        throw Exception(
          'Use the Supabase project URL and publishable key. Never enter a secret.',
        );
      }
      final t = CloudTeam(url, key);
      try {
        await t.authenticate(mode, d);
      } catch (_) {
        await t.db.dispose();
        rethrow;
      }
      fields['password']?.clear();
      try {
        await SharedPreferencesAsync().setString(
          'ridgeCloud',
          jsonEncode([url, key]),
        );
      } catch (_) {}
      if (!mounted) return;
      final onboarding = mode == 'register' && openCatalogue;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) =>
              Agenda(preview: t.leads, team: t, onboarding: onboarding),
        ),
      );
    } else {
      await team!.call(mode, {
        ...d,
        'id': id,
        'role': role,
        'active': active,
        'rights': rights.toList(),
      });
      await team!.load();
      if (mounted) select('dashboard');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = team;
    final title = {
      'login': 'Team sign in',
      'register': 'Register company',
      'join': 'Activate employee',
      'dashboard': 'My dashboard',
      'company': 'Company settings',
      'invite': 'Add employee',
      'permissions': 'Access control',
    }[mode]!;
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (t == null && !kIsWeb)
            IconButton(
              tooltip: 'App icon',
              onPressed: () => chooseLauncher(context),
              icon: const Icon(Icons.apps),
            ),
        ],
        leading: BackButton(
          onPressed: () =>
              mode == 'dashboard' || mode == 'login' || mode == widget.start
              ? Navigator.pop(context)
              : select(t == null ? 'login' : 'dashboard'),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (t != null && mode == 'dashboard') ...[
                  Text(t.brand, style: heading),
                  Text("${t.state['name']} · ${t.state['role']}"),
                  const SizedBox(height: 16),
                  if (t is CloudTeam) operations(t),
                  for (final a in Activity.values)
                    if (t.leads.any((v) => v.stage == a))
                      ListTile(
                        title: Text(a.label),
                        trailing: Text(
                          '${t.leads.where((v) => v.stage == a).length}',
                        ),
                      ),
                  OutlinedButton(
                    onPressed: () => run(() async {
                      await t.load();
                      if (context.mounted) Navigator.pop(context);
                    }),
                    child: const Text('Refresh records'),
                  ),
                  if (t.admin) ...[
                    FilledButton(
                      onPressed: () => select('company', t.state['profile']),
                      child: const Text('Company settings'),
                    ),
                    OutlinedButton(
                      onPressed: () => select('invite'),
                      child: const Text('Add employee'),
                    ),
                    const Text('Users & permissions', style: heading),
                    for (final u in t.state['users'])
                      ListTile(
                        title: Text(u['name']),
                        subtitle: Text(
                          "${u['email']}\n${u['role']} · ${u['department']} · ${u['active'] != 1
                              ? 'Disabled'
                              : u['joined'] == false
                              ? 'Invited'
                              : 'Active'}",
                        ),
                        onTap: u['role'] == 'Super Admin'
                            ? null
                            : () => select('permissions', u),
                      ),
                  ],
                  if (t.can('export'))
                    TextButton(
                      onPressed: () => run(() async {
                        final data = await t.call('export');
                        await Clipboard.setData(
                          ClipboardData(text: jsonEncode(data)),
                        );
                        if (mounted) {
                          setState(
                            () => error = 'Records copied as JSON. Clear the clipboard after use.',
                          );
                        }
                      }),
                      child: const Text('Copy JSON export'),
                    ),
                  if (t.can('import') && t.can('create')) ...[
                    field('batch', 'Import Ridge JSON · new IDs only'),
                    OutlinedButton(
                      onPressed: () => run(() async {
                        final rows =
                            jsonDecode(fields['batch']!.text)['tasks'] as List;
                        await t.call('import', {
                          'tasks': [
                            for (final r in rows) Task.read(r).toJson(),
                          ],
                        });
                        await t.load();
                        fields['batch']!.clear();
                      }),
                      child: const Text('Import new records'),
                    ),
                  ],
                  if (t.can('delete'))
                    ExpansionTile(
                      title: const Text('Delete records'),
                      children: [
                        for (final r in t.state['tasks'])
                          ListTile(
                            title: Text(r['name']),
                            trailing: const Icon(Icons.delete_outline),
                            onTap: () => run(() async {
                              if (await showDialog<bool>(
                                    context: context,
                                    builder: (c) => AlertDialog(
                                      title: Text("Delete ${r['name']}?"),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(c, false),
                                          child: const Text('Cancel'),
                                        ),
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(c, true),
                                          child: const Text(
                                            'Delete permanently',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ) ==
                                  true) {
                                await t.call('delete', {
                                  'id': r['id'],
                                  '_rev': r['_rev'],
                                });
                                await t.load();
                              }
                            }),
                          ),
                      ],
                    ),
                  TextButton(
                    onPressed: () => run(() async {
                      try {
                        await t.call('logout');
                      } finally {
                        t.token = '';
                        if (context.mounted) {
                          Navigator.popUntil(context, (r) => r.isFirst);
                        }
                      }
                    }),
                    child: const Text('Sign out'),
                  ),
                ] else ...[
                  if (t == null) ...[
                    Text(
                      'Ridge',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: lookOf(context).main,
                      ),
                    ),
                    if (mode == 'register')
                      const Text('Set up your company and first Super Admin.'),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (mode != 'login')
                          TextButton(
                            onPressed: busy ? null : () => select('login'),
                            child: const Text('Sign in'),
                          ),
                        if (mode != 'join')
                          TextButton(
                            onPressed: busy ? null : () => select('join'),
                            child: const Text('Activate employee account'),
                          ),
                        if (mode != 'register')
                          TextButton(
                            onPressed: busy ? null : () => select('register'),
                            child: const Text('Register company'),
                          ),
                      ],
                    ),
                    if (mode == 'join')
                      const Text(
                        'Use the email your Super Admin added. Choose your own password and verify the email.',
                      ),
                    const SizedBox(height: 12),
                  ],

                  if (['company', 'register', 'invite'].contains(mode) &&
                      (t is! CloudTeam || t.voice))
                    Row(
                      children: [
                        const Expanded(child: Text('Dictate profile details')),
                        Mic(
                          onText: (v) => fillSpoken(v, {
                            for (final k in [
                              'name',
                              'department',
                              'company',
                              'phone',
                              'email',
                            ])
                              if (fields[k] != null) k: fields[k]!,
                          }),
                        ),
                      ],
                    ),
                  if (mode == 'company' || mode == 'register') ...[
                    field('company', 'Company name'),
                    field('address', 'Address'),
                    field('phone', 'Phone'),
                    field('email', 'Business email'),
                    field('gst', 'GSTIN (optional)'),
                    field('commission', 'Freelancer commission % · optional'),
                    SwitchListTile(
                      title: const Text('Payments'),
                      value: payments,
                      onChanged: (v) => setState(() => payments = v),
                    ),
                    SwitchListTile(
                      title: const Text('Quality checks'),
                      value: quality,
                      onChanged: (v) => setState(() => quality = v),
                    ),
                    SwitchListTile(
                      title: const Text('Voice input'),
                      value: voice,
                      onChanged: (v) => setState(() => voice = v),
                    ),
                    if (mode == 'register')
                      CheckboxListTile(
                        value: openCatalogue,
                        onChanged: (v) => setState(() => openCatalogue = v!),
                        title: const Text(
                          'Open catalogue setup after registration',
                        ),
                      ),
                    if (mode == 'register')
                      const Text(
                        'Next, open Dashboard → Catalogue to add your first roofing product.',
                      ),
                  ],
                  if (mode == 'invite' || mode == 'register')
                    field(
                      'name',
                      mode == 'register' ? 'Super Admin name' : 'Employee name',
                    ),
                  if (t == null || mode == 'invite') ...[
                    field('login', 'Login email'),
                    if (mode != 'invite' || t is! CloudTeam)
                      field('password', 'Password · 12+ characters')
                    else
                      const Text(
                        'The employee activates this email from the start screen.',
                      ),
                  ],
                  if (mode == 'invite' || mode == 'permissions') ...[
                    field('department', 'Department'),
                    DropdownButtonFormField<String>(
                      initialValue: role,
                      items: [
                        for (final r in [
                          'Sales',
                          'Employee',
                          'Manager',
                          'Admin',
                        ])
                          DropdownMenuItem(value: r, child: Text(r)),
                      ],
                      onChanged: (v) => setState(() => role = v!),
                    ),
                    if (mode == 'permissions')
                      SwitchListTile(
                        title: const Text('Enable login'),
                        value: active,
                        onChanged: (v) => setState(() => active = v),
                      ),
                    for (final r in [
                      'view',
                      'create',
                      'edit',
                      'delete',
                      'import',
                      'export',
                      'team',
                      if (t is CloudTeam) ...[
                        'voice',
                        'assign',
                        'catalogue',
                        'finance',
                      ],
                    ])
                      CheckboxListTile(
                        title: Text(
                          r == 'team'
                              ? 'All company leads (otherwise own only)'
                              : r.toUpperCase(),
                        ),
                        value: rights.contains(r),
                        onChanged: (v) => setState(() {
                          if (v == true) {
                            rights.addAll(['view', r]);
                          } else if (r == 'view') {
                            rights.clear();
                          } else {
                            rights.remove(r);
                          }
                        }),
                      ),
                  ],
                  FilledButton(
                    onPressed: busy ? null : () => run(submit),
                    child: Text(
                      mode == 'login'
                          ? 'Sign in'
                          : mode == 'register'
                          ? 'Create company & Super Admin'
                          : mode == 'join'
                          ? 'Activate employee account'
                          : 'Save',
                    ),
                  ),
                ],
                if (busy) const LinearProgressIndicator(),
                if (error.isNotEmpty)
                  Text(error, style: const TextStyle(color: Colors.red)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
