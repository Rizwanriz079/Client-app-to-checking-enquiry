part of 'main.dart';

typedef Data = Map<String, dynamic>;

class Team {
  final String url;
  String token = '';
  Data state = {};
  Team(this.url);
  Data get templates => state['templates'] ?? {};
  Future<void> saveTemplates(Data value) async {
    state['templates'] = value;
  }

  bool can(String right) => state['rights'].contains(right);
  bool get admin => state['role'] == 'Super Admin';
  bool get employeeReport => admin || (state['role']=='Admin' && can('view') && can('employee_report'));
  bool get canAddStaff => admin || (
    can('view') && can('add_staff') &&
    (state['department'] ?? '').toString().trim().isNotEmpty &&
    (state['role'] == 'Manager' ||
      (state['role'] == 'Employee' && staffTitle(state).toLowerCase() == 'sales manager'))
  );
  String get brand => state['profile']['company'];
  List<Data> get activeRows => List<Data>.from(
    state['tasks'],
  ).where((r) => r['extras']?['removedAt'] == null).toList();
  List<Data> get archivedRows => admin
      ? List<Data>.from(
          state['tasks'],
        ).where((r) => r['extras']?['removedAt'] is String).toList()
      : [];
  List<Task> get leads => activeRows.map(Task.read).toList();
  Future<void> recover(Data r, bool purge) async {
    if (!admin || !archivedRows.any((x) => identical(r, x)))
      throw StateError('Refresh records');
    if (purge) {
      await call('delete', {'id': r['id'], '_rev': r['_rev']});
      state['tasks'].removeWhere((x) => x['id'] == r['id']);
    } else {
      final clean = Data.from(r['extras'])
        ..remove('removedAt')
        ..remove('removedBy');
      await save(Task.read({...r, 'extras': clean}), restoring: true);
    }
  }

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

  Future<void> save(Task t, {bool restoring = false}) async {
    final old = (state['tasks'] as List)
        .where((x) => x['id'] == t.id)
        .firstOrNull;
    final removed = old?['extras']?['removedAt'] != null;
    if (removed != restoring ||
        (restoring || t.extras['removedAt'] != null) && !admin)
      throw StateError('Record unavailable');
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
  final Future<void> Function(Task)? openRecord;
  const Accounts({
    super.key,
    this.openRecord,
    this.session,
    this.start = 'login',
  });
  @override
  State<Accounts> createState() => _AccountsState();
}

class _AccountsState extends State<Accounts> {
  DateTimeRange? reportPeriod;
  Team? get team => widget.session;
  final fields = <String, TextEditingController>{};
  late String mode = team == null
      ? widget.start
      : widget.start == 'data'
      ? 'data'
      : widget.start == 'catalogue' && team is CloudTeam && team!.can('view')
      ? 'catalogue'
      : team!.admin && ['company', 'employees', 'access'].contains(widget.start)
      ? widget.start
      : 'dashboard';
  bool showPassword = false;
  String person = '';
  String get directory => widget.start == 'access' ? 'access' : 'employees';
  String error = '', role = '';
  bool busy = false, active = true;
  int? id;
  bool ownerStep = false;
  void previous() {
    if (busy) return;
    if (mode == 'register' && ownerStep) {
      setState(() {
        ownerStep = false;
        error = '';
      });
    } else if (mode == 'permissions') {
      select(directory);
    } else if (team == null && mode != widget.start) {
      select(widget.start);
    } else if (mode == 'dashboard' || mode == 'login' || mode == widget.start) {
      Navigator.pop(context);
    } else {
      select(team == null ? 'login' : 'dashboard');
    }
  }

  void nextCompany() {
    if(!tenDigits(fields['phone']?.text??'')){
      setState(()=>error=phoneHint);
      return;
    }
    final missing = [
      'company',
      'address',
      'phone',
      'email',
    ].any((k) => fields[k]?.text.trim().isEmpty ?? true);
    if (missing || !validEmail(fields['email']?.text ?? '')) {
      setState(
        () => error =
            'Enter the company name, address, phone and a valid business email.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      error = '';
      ownerStep = true;
    });
  }

  late Data config = team is CloudTeam ? (team as CloudTeam).config : {};
  bool quality = false, quotes = false, payments = false, voice = true;
  @override
  void initState() {
    super.initState();
    if (mode == 'company' && team?.admin == true) {
      select('company', team!.state['profile']);
    }
    if (team == null) {
      fields['url'] = TextEditingController(text: projectUrl);
      fields['key'] = TextEditingController(text: projectKey);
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

  List<Widget> assignmentFields(Team t) {
    final groups = loadGroups(t);
    final ctrl = fields.putIfAbsent(
      'department',
      () => TextEditingController(),
    );
    final opts = groups[ctrl.text] ?? {};
    return [
      rolePicker(
        'Department',
        ctrl.text,
        groups.keys.where((k) => groups[k]!.isNotEmpty),
        (d) => setState(() {
          ctrl.text = d;
          role = '';
          rights.clear();
        }),
      ),
      rolePicker(
        'Role',
        role,
        opts.keys,
        (v) => setState(() {
          role = v;
          rights = opts[v]!.toSet();
        }),
      ),
      if (opts.containsKey(role))
        TextButton(
          onPressed: () => setState(() => rights = opts[role]!.toSet()),
          child: Text('Reset to $role defaults'),
        ),
    ];
  }

  void redrawTeam() => setState(() {});
  void select(String m, [Data? data]) {
    setState(() {
      mode = m;
      ownerStep = false;
      error = '';
      id = data?['id'];
      person = data?['name'] ?? '';
      showPassword = false;
      role = data == null ? '' : staffTitle(data);
      active = data?['active'] != 0;
      rights = data?['rights'] == null
          ? {'view', 'create', 'edit'}
          : readRights(data!).where(grants.containsKey).toSet();
      for (final k in fields.keys) {
        if (k != 'url' &&
            k != 'key' &&
            !(k == 'login' && (m == 'login' || m == 'join'))) {
          fields[k]!.text = data?[k]?.toString() ?? '';
        }
      }
      if (m == 'company') {
        voice = data?['voice'] ?? true;
        quality = data?['quality'] ?? false;
        quotes = team is CloudTeam && (team as CloudTeam).quotes;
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
          (fields[k] ??= TextEditingController()).text = k=='phone'?localNumber(data![k].toString()):data![k].toString();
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
      inputFormatters:k=='phone'?phoneInputs:k=='commission'||k.startsWith('amount')?decimalInputs:null,
      keyboardType:k=='commission'||k.startsWith('amount')?const TextInputType.numberWithOptions(decimal:true): ['login', 'email'].contains(k)
          ? TextInputType.emailAddress
          : k == 'phone'
          ? TextInputType.phone
          : null,
      textInputAction: k == 'login'
          ? TextInputAction.next
          : TextInputAction.done,
      maxLength:k=='phone'?10:null,
      obscureText: k == 'password' && !showPassword,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(switch (k) {
          'password' => Icons.lock_outline,
          'email' || 'login' => Icons.mail_outline,
          'phone' => Icons.phone_outlined,
          'name' => Icons.person_outline,
          _ => Icons.business_outlined,
        }),
        suffixIcon: k != 'password'
            ? null
            : IconButton(
                tooltip: showPassword ? 'Hide password' : 'Show password',
                onPressed: () => setState(() => showPassword = !showPassword),
                icon: Icon(
                  showPassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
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
    if(mode=='company'||mode=='register'){
      if(!tenDigits(fields['phone']?.text??'')) throw Exception(phoneHint);
      if(!validEmail(fields['email']?.text??'')) throw Exception('Enter a valid business email.');
      if((fields['company']?.text.trim()??'').isEmpty || (fields['address']?.text.trim()??'').isEmpty) throw Exception('Enter company name and address.');
      final pct=fields['commission']?.text.trim()??'';
      if(pct.isNotEmpty && (!validDecimal(pct,digits:3)||double.parse(pct)>100)) throw Exception('Commission must be between 0 and 100%.');
    }
    final d = {
      for (final entry in fields.entries)
        if (!['url', 'key', 'batch'].contains(entry.key))
          entry.key: entry.value.text,
      'voice': voice,
      'payments': payments,
      if (mode == 'company') ...{'quotations': quotes, 'crm': config},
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
        try {
          await t.authenticate(mode, d);
        } on ConfirmEmail catch (confirmation) {
          if (!mounted) {
            await t.db.dispose();
            return;
          }
          if (!await verifyMail(
            context,
            t,
            (d['login'] as String).trim(),
            false,
            limited: confirmation.limited,
          )) {
            await t.db.dispose();
            return;
          }
        }
        if (mode != 'register' &&
            await t.db.rpc('ashcrest_password_pending') == true) {
          if (!mounted ||
              !await changeTemporary(context, t, d['password'] as String)) {
            await t.stop();
            await t.db.dispose();
            return;
          }
          fields['password']?.clear();
        }
        t.state = await t.call(
          mode == 'register' ? 'register' : 'join',
          mode == 'register' ? d : null,
        );
        await t.readFlag();
        final isAdmin =
            t.admin ||
            t.state['role'] == 'Admin' ||
            staffTitle(t.state).toLowerCase() == 'admin';
        if (mode != 'register' && isAdmin != (mode == 'login')) {
          await t.stop();
          throw Exception(
            isAdmin
                ? 'Choose Admin to sign in.'
                : 'Choose Employee to sign in.',
          );
        }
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
      if (mode == 'register') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => TeamSetup(team: t, firstRun: true)),
        );
        return;
      }
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => Agenda(preview: t.leads, team: t),
        ),
      );
    } else {
      if (mode == 'permissions' && role.isEmpty) {
        throw Exception('Select a role');
      }
      await team!.call(mode, {
        ...d,
        'id': id,
        'role': role,
        'active': active,
        'rights': rights.toList(),
      });
      await team!.load();
      if (mode == 'company' && team is CloudTeam) {
        await (team as CloudTeam).saveFlag(quotes);
        await (team as CloudTeam).storeConfig(config);
      }
      if (mounted) {
        if (mode == 'permissions') {
          select(directory);
        } else if (widget.start == 'company') {
          Navigator.pop(context);
        } else {
          select('dashboard');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = team;
    final title = {
      'login': '',
      'register': ownerStep ? 'Super Admin' : 'Register company',
      'employees': 'Employees',
      'access': 'Access control',
      'join': '',
      'catalogue': 'Roofing catalogue',
      'dashboard': t?.admin == true ? 'Company dashboard' : 'Sales dashboard',
      'data': 'Transfer leads',
      'company': 'Company settings',
      'invite': 'Add employee',
      'permissions': 'Access control',
    }[mode]!;
    final registering = mode == 'register';
    final signingIn = mode == 'login' || mode == 'join';
    return PopScope(
      canPop:
          mode != "permissions" &&
          !(team == null &&
              mode != widget.start &&
              widget.start == 'register') &&
          !busy &&
          !(registering && ownerStep),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !busy) previous();
      },
      child: Scaffold(
        appBar: signingIn
            ? null
            : AppBar(
                title: Text(title),

                automaticallyImplyLeading: false,
                leading: t == null && !ownerStep && mode == widget.start
                    ? null
                    : BackButton(onPressed: previous),
              ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: ListView(
                shrinkWrap: t == null,
                key: ValueKey(signingIn ? 'auth' : '$mode-$ownerStep'),
                padding: const EdgeInsets.all(16),
                children: [
                  if (t != null &&
                      t.admin &&
                      ['employees', 'access'].contains(mode)) ...[
                    Text(
                      mode == 'access'
                          ? 'Select a person to review or change permissions.'
                          : 'Team directory',
                      style: type(15, color: muted),
                    ),
                    const SizedBox(height: 12),
                    if (t.state['users'].isEmpty)
                      const Text('No employees yet.'),
                    for (final u in t.state['users'])
                      Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          leading: CircleAvatar(
                            child: Text(
                              u['name']
                                  .toString()
                                  .trim()
                                  .characters
                                  .take(1)
                                  .toString()
                                  .toUpperCase(),
                            ),
                          ),
                          title: Text(u['name']),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                [
                                  staffTitle(u),
                                  u['department'],
                                  if (u['active'] == 0 || u['active'] == false)
                                    'Disabled',
                                ].whereType<String>().join(' · '),
                              ),
                              if (mode == 'employees')
                                Text(
                                  u['email'] ?? '',
                                  style: type(13, color: muted),
                                )
                              else
                                Padding(
                                  padding: const EdgeInsets.only(top: 5),
                                  child: Text(
                                    u['role'] == 'Super Admin'
                                        ? 'Full access · Locked'
                                        : "${readRights(u).where(grants.containsKey).length} permissions · Voice ${readRights(u).contains('voice') ? 'on' : 'off'}",
                                    style: type(
                                      13,
                                      color: lookOf(context).main,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          trailing: mode == 'employees'
                              ? null
                              : Icon(
                                  u['role'] == 'Super Admin'
                                      ? Icons.lock_outline
                                      : Icons.chevron_right,
                                ),
                          onTap:
                              mode == 'employees' || u['role'] == 'Super Admin'
                              ? null
                              : () => select('permissions', u),
                        ),
                      ),
                  ] else if (mode == 'catalogue' && t is CloudTeam) ...[
                    catalogue(t),
                  ] else if (t != null && mode == 'dashboard') ...[
                    if (t is CloudTeam && t.employeeReport && !t.admin)
                      EmployeeReport(t, reportPeriod, change:(v)=>setState(()=>reportPeriod=v), key:ObjectKey(t.state)),
                    if (t.admin)
                      CompanyReport(
                        t,
                        (task) async {
                          if (widget.openRecord != null) {
                            await widget.openRecord!(task);
                            if (mounted) redrawTeam();
                          }
                        },
                        (v) => setState(() => reportPeriod = v),
                        reportPeriod,
                      ),
                    if (!t.admin)
                      box(context, [
                        section(context, Icons.insights, 'My sales'),
                        Builder(
                          builder: (_) {
                            final own = t.activeRows.where(
                              (a) => a['_owner'] == t.state['uid'],
                            );
                            final won = own
                                .where(
                                  (r) => [
                                    'confirmed',
                                    'roofing',
                                    'quality',
                                    'done',
                                  ].contains(r['stage']),
                                )
                                .length;
                            return Text(
                              '${own.length} assigned   ·   $won confirmed or later',
                            );
                          },
                        ),
                      ]),
                    if (t is CloudTeam) operations(t),
                    OutlinedButton(
                      onPressed: () => run(() async {
                        await t.load();
                        if (mounted) redrawTeam();
                      }),
                      child: const Text('Refresh records'),
                    ),
                  ] else if (t != null && mode == 'data') ...[
                    if (t.can('export'))
                      FilledButton(
                        onPressed: () => run(() async {
                          final data = await t.call('export');
                          if (mounted) await jsonView(context, data, true);
                        }),
                        child: const Text('View & copy JSON'),
                      ),
                    if (t.can('import') && t.can('create')) ...[
                      field('batch', 'Paste JSON · new IDs only'),
                      TextButton(
                        onPressed: () => run(() async {
                          await jsonView(
                            context,
                            jsonDecode(fields['batch']!.text),
                            false,
                          );
                        }),
                        child: const Text('Preview records'),
                      ),
                      OutlinedButton(
                        onPressed: () => run(() async {
                          final rows =
                              jsonDecode(fields['batch']!.text)['tasks']
                                  as List;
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
                  ] else ...[
                    if (t == null) ...[
                      if (registering)
                        setupHeader(
                          ownerStep ? 2 : 1,
                          ownerStep
                              ? 'Create the owner account'
                              : 'Company details',
                          ownerStep
                              ? 'Use your own email to manage the company and team.'
                              : 'Enter your business contact information.',
                        )
                      else ...[
                        const Center(child: AshMark(60)),
                        const SizedBox(height: 14),
                        Text(
                          'Ashcrest Roofings',
                          textAlign: TextAlign.center,
                          style: type(24, weight: FontWeight.w700),
                        ),
                        const SizedBox(height: 22),
                        box(context, [
                          Row(
                            children: [
                              for (final m in ['login', 'join'])
                                Expanded(
                                  child: mode == m
                                      ? FilledButton(
                                          style: FilledButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                            ),
                                          ),
                                          onPressed: () {},
                                          child: Text(
                                            m == 'login' ? 'Admin' : 'Employee',
                                          ),
                                        )
                                      : TextButton(
                                          style: TextButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                            ),
                                          ),
                                          onPressed: busy
                                              ? null
                                              : () => select(m),
                                          child: Text(
                                            m == 'login' ? 'Admin' : 'Employee',
                                          ),
                                        ),
                                ),
                            ],
                          ),
                        ], pad: 5),
                        Text(
                          mode == 'login'
                              ? 'Use your Admin or Super Admin email.'
                              : 'Use your work email and the temporary password for your first sign-in.',
                          style: type(14, color: muted),
                        ),
                      ],
                      const SizedBox(height: 12),
                    ],

                    if ((mode == 'company' || (registering && !ownerStep)) &&
                        (t is! CloudTeam || t.voice))
                      Row(
                        children: [
                          const Expanded(
                            child: Text('Dictate profile details'),
                          ),
                          Mic(
                            team: t is CloudTeam ? t : null,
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
                    if (mode == 'company' || (registering && !ownerStep)) ...[
                      field('company', 'Company name'),
                      if(mode=='company') const Text('Used on quotations and in your workspace. The installed app stays Ashcrest Roofings.'),
                      const SizedBox(height:12),
                      field('address', 'Address'),
                      field('phone', 'Phone'),
                      field('email', 'Business email'),
                      field('gst', 'GSTIN (optional)'),
                    ],
                    if (mode == 'company') ...[
                      field('commission', 'Freelancer commission % · optional'),
                      section(context, Icons.tune, 'Workspace features'),
                      SwitchListTile(
                        title: const Text('Quotations'),
                        subtitle: Text(
                          (t?.state['profile'] as Map?)?.containsKey(
                                    'quotations',
                                  ) ==
                                  true
                              ? 'Enable quotes for your team.'
                              : 'Save to apply this to the team.',
                        ),
                        value: quotes,
                        onChanged: (v) => setState(() => quotes = v),
                      ),
                      if (t is CloudTeam)
                        ListTile(
                          leading: const Icon(Icons.description_outlined),
                          title: const Text('Quotation templates'),
                          subtitle: Text(
                            designFor(
                              config,
                              scopeOf(config['default']),
                            )['label'],
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () async {
                            final next = await Navigator.push<Data>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => TemplateEditor(config, t.brand),
                              ),
                            );
                            if (mounted && next != null)
                              setState(() => config = next);
                          },
                        ),
                      SwitchListTile(
                        title: const Text('WhatsApp on leads'),
                        subtitle: const Text('Allow shortcuts for Super Admin and staff selected in Access control.'),
                        value: config['leadChat'] != false,
                        onChanged: (v) => setState(() => config['leadChat'] = v),
                      ),
                      SwitchListTile(
                        title: const Text('Payments'),
                        value: payments,
                        onChanged: (v) => setState(() => payments = v),
                      ),
                      SwitchListTile(
                        title: const Text('Quality checks'),
                        subtitle: const Text(
                          'Show the checklist during the Quality check activity.',
                        ),
                        value: quality,
                        onChanged: (v) => setState(() => quality = v),
                      ),
                      if (quality && t is CloudTeam)
                        inspectorField(
                          t,
                          config['qcId'],
                          (v) => setState(() {
                            config['qcId'] = v;
                            config['qcName'] = inspectorName(t, v);
                          }),
                        ),
                      SwitchListTile(
                        title: const Text('Voice input'),
                        value: voice,
                        onChanged: (v) => setState(() => voice = v),
                      ),
                    ],
                    if (registering && ownerStep)
                      field('name', 'Super Admin name'),
                    if (t == null && (!registering || ownerStep)) ...[
                      field('login', 'Login email'),
                      field(
                        'password',
                        signingIn ? 'Password' : 'Password · 12+ characters',
                      ),
                    ],
                    if (mode == 'permissions') ...[
                      ListTile(contentPadding:EdgeInsets.zero,
                        leading:const CircleAvatar(child:Icon(Icons.person_outline)),
                        title:Text(person, style:heading),
                        subtitle:Text('${rights.length} of ${grants.length} permissions selected')),
                      const SizedBox(height:16),
                      ...assignmentFields(t!),
                      const Text('Changing the role loads its defaults. Save applies these choices to this person only.'),
                      SwitchListTile(
                        title: const Text('Enable login'),
                        value: active,
                        onChanged: (v) => setState(() => active = v),
                      ),
                      PermissionList(rights, redrawTeam, isAdmin:role=="Admin"),
                    ],
                    FilledButton(
                      onPressed: busy
                          ? null
                          : registering && !ownerStep
                          ? nextCompany
                          : () => run(submit),
                      child: busy
                          ? spinner()
                          : Text(
                              mode == 'login'
                                  ? 'Sign in'
                                  : mode == 'register'
                                  ? (ownerStep ? 'Create Super Admin' : 'Next')
                                  : mode == 'join'
                                  ? 'Sign in'
                                  : 'Save',
                            ),
                    ),
                  ],
                  if (registering && !ownerStep)
                    TextButton(
                      onPressed: busy ? null : () => select('login'),
                      child: const Text('Already registered? Sign in'),
                    ),
                  if (t == null && !registering)
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => run(() async {
                              final mail = fields['login']!.text.trim();
                              if (!validEmail(mail)) {
                                throw Exception(
                                  'Enter your login email first.',
                                );
                              }
                              final client = CloudTeam(
                                fields['url']!.text.trim(),
                                fields['key']!.text.trim(),
                              );
                              try {
                                await client.db.auth.resetPasswordForEmail(
                                  mail,
                                  redirectTo: emailReturn,
                                );
                                if (!context.mounted) return;
                                if (await verifyMail(
                                      context,
                                      client,
                                      mail,
                                      true,
                                    ) &&
                                    context.mounted) {
                                  fields['password']?.clear();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Password updated. Sign in again.',
                                      ),
                                    ),
                                  );
                                }
                              } finally {
                                await client.db.dispose();
                              }
                            }),
                      child: const Text('Forgot password?'),
                    ),
                  if (error.isNotEmpty)
                    Text(error, style: const TextStyle(color: Colors.red)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AdminTools extends StatelessWidget {
  final Team team;
  final VoidCallback refresh;
  const AdminTools(this.team, this.refresh, {super.key});
  @override
  Widget build(BuildContext context) {
    if (!team.admin) return const SizedBox.shrink();
    return Card(
      color: Colors.white,
      elevation: 0,
      child: Column(
        children: [
          const ListTile(
            title: Text(
              'Super Admin',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          for (final (target, label, icon) in [
            ('access', 'Access control', Icons.admin_panel_settings_outlined),
            ('employees', 'Employees', Icons.people_outline),
            ('add', 'Add employee', Icons.person_add_alt),
            ('roles', 'Departments & roles', Icons.account_tree_outlined),
            ('company', 'Company settings', Icons.business),
            if (team is CloudTeam)
              ('broadcast', 'WhatsApp broadcast', Icons.campaign_outlined),
          ])
            ListTile(
              leading: Icon(icon, color: teal),
              title: Text(label),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                if (target == 'broadcast') {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => BroadcastPage(team as CloudTeam),
                    ),
                  );
                  return;
                }
                if (target == 'copy') {
                  await Clipboard.setData(
                    ClipboardData(text: team.state['cid'].toString()),
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Company code copied')),
                    );
                  }
                  return;
                }
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => target == 'roles' || target == 'add'
                        ? TeamSetup(team: team, departments: target == 'roles')
                        : Accounts(session: team, start: target),
                  ),
                );
                if (context.mounted) refresh();
              },
            ),
        ],
      ),
    );
  }
}



