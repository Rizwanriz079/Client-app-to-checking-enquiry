part of 'main.dart';

bool validEmail(String s) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s.trim());
Widget setupHeader(int step, String title, String hint) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(
      'Step $step of 5',
      style: const TextStyle(fontWeight: FontWeight.w600),
    ),
    const SizedBox(height: 8),
    LinearProgressIndicator(value: step / 5),
    const SizedBox(height: 22),
    Text(title, style: heading),
    const SizedBox(height: 6),
    Text(hint),
    const SizedBox(height: 22),
  ],
);

const grants = {
  'view': 'View',
  'create': 'Create',
  'edit': 'Edit',
  'delete': 'Delete',
  'import': 'Import',
  'export': 'Export',
  'team': 'View all company leads',
  'sales_values': 'Show sales amounts on dashboards',
  'employee_report': 'Employee sales report (Admin only)',
  'assign': 'Assign leads and jobs',
  'add_staff': 'Add employees in own department (managers only)',
  'voice': 'Voice input',
  'whatsapp': 'WhatsApp lead shortcut',
  'catalogue': 'Manage catalogue (manager access)',
  'finance': 'Payments and commission',
};
String cleanTitle(String s) => s.trim().replaceAll(RegExp(r'\s+'), ' ');
bool validTitle(String s) =>
    s.isNotEmpty &&
    s.length <= 60 &&
    s.toLowerCase().replaceAll(RegExp('[^a-z]'), '') != 'superadmin';
List<String> readRights(Data row) {
  final raw = row['rights'];
  return List<String>.from(raw is String ? jsonDecode(raw) : raw ?? []);
}

String staffTitle(Data row) {
  if (row['role'] == 'Super Admin') return 'Super Admin';
  return readRights(
        row,
      ).where((r) => r.startsWith('title:')).firstOrNull?.substring(6) ??
      row['role'] ??
      '';
}

// Only the SQL grant names authorize operations. The title is display metadata.
Data encodeStaff(Data row) {
  final title = cleanTitle(row['role'] ?? '');
  if (!validTitle(title)) throw Exception('Choose a valid employee role.');
  final granted = readRights(row).where(grants.containsKey).toSet();
  if (!granted.contains('view')) granted.clear();
  if (!granted.contains('create')) granted.remove('import');
  if (title != 'Admin') granted.remove('employee_report');
  final base = title == 'Admin' && granted.contains('employee_report')
      ? 'Admin'
      : granted.contains('catalogue')
      ? 'Manager'
      : ['Manager', 'Admin', 'Sales'].contains(title)
      ? title
      : 'Employee';
  return {
    ...row,
    'role': base,
    'rights': [...granted, if (title != base) 'title:$title'],
  };
}

typedef Departments = Map<String, Map<String, List<String>>>;
Departments loadGroups(Team team) => {
  for (final d in team.templates.entries)
    if (d.value is Map)
      d.key: {
        for (final r in (d.value as Map).entries)
          if (r.key is String && validTitle(r.key) && r.value is List)
            r.key: List<String>.from(
              r.value,
            ).where(grants.containsKey).toList(),
      },
};

class PermissionList extends StatelessWidget {
  final Set<String> rights;
  final VoidCallback changed;
  final bool isAdmin;
  const PermissionList(this.rights, this.changed, {super.key, this.isAdmin=false});
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (final r in grants.keys) if (r!='employee_report'||isAdmin) ...[
          if (const ['view','import','team','voice'].contains(r))
            ListTile(title: Text(const {'view':'Lead records','import':'Data transfer','team':'Team management','voice':'Tools & services'}[r]!,style:type(16,color:Theme.of(context).colorScheme.primary))),
          CheckboxListTile(
            dense: true,
            title: Text(grants[r]!, style: type(15)),
            value: rights.contains(r),
            onChanged: (yes) {
              if (yes == true) {
                rights.addAll(['view', if (r == 'import') 'create', r]);
              } else if (r == 'view') {
                rights.clear();
              } else {
                rights.remove(r);
                if (r == 'create') rights.remove('import');
              }
              changed();
            },
          ),],
      ],
    ),
  );
}

Widget rolePicker(
  String label,
  String current,
  Iterable<String> options,
  ValueChanged<String> change,
) => Padding(
  padding: const EdgeInsets.only(bottom: 14),
  child: DropdownButtonFormField<String>(
    key: ValueKey('$label-$current'),
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    initialValue: current.isEmpty ? null : current,
    items: [
      for (final v in {...options, if (current.isNotEmpty) current})
        DropdownMenuItem(
          value: v,
          child: Text(v, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (v) {
      if (v != null && v != current) change(v);
    },
  ),
);

class TeamSetup extends StatefulWidget {
  final Team team;
  final bool firstRun, departments;
  const TeamSetup({
    super.key,
    required this.team,
    this.firstRun = false,
    this.departments = false,
  });
  @override
  State<TeamSetup> createState() => _TeamSetupState();
}

class _TeamSetupState extends State<TeamSetup> {
  Team get team => widget.team;
  final department = TextEditingController(),
      title = TextEditingController(),
      name = TextEditingController(),
      email = TextEditingController(),
      temporary = TextEditingController();
  String dept = '', role = '', error = '', saved = '';
  bool busy = false;
  int step = 3;
  late final Departments groups;
  final rights = <String>{};
  @override
  void initState() {
    super.initState();
    if (!team.admin && team.canAddStaff) {
      dept = team.state['department'];
      role = 'Employee';
      rights.addAll(['view', if (team.can('edit')) 'edit']);
      groups = {dept: {role: rights.toList()}};
      step = 5;
      return;
    }
    groups = loadGroups(team);
    if (!widget.firstRun &&
        !widget.departments &&
        groups.values.any((v) => v.isNotEmpty)) {
      step = 5;
    }
  }

  @override
  void dispose() {
    for (final c in [department, title, name, email, temporary]) {
      c.dispose();
    }
    super.dispose();
  }

  void chooseRole(String r) {
    role = r;
    title.text = r;
    rights
      ..clear()
      ..addAll(groups[dept]?[r] ?? <String>[]);
    error = '';
    saved = '';
  }

  void chooseDept(String v) {
    dept = v;
    department.clear();
    chooseRole('');
  }

  void move(int n) {
    FocusScope.of(context).unfocus();
    setState(() {
      step = n;
      error = '';
      saved = '';
    });
  }

  void finish() {
    if (widget.firstRun) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) =>
              Agenda(preview: team.leads, team: team, onboarding: true),
        ),
      );
    } else {
      Navigator.pop(context);
    }
  }

  void back() {
    if (busy) return;
    if (step == 3 || step == 5 && !widget.firstRun) {
      finish();
    } else {
      move(step == 5 && dept.isEmpty ? 3 : step - 1);
    }
  }

  Future<void> next({bool another = false}) async {
    if (busy || !team.canAddStaff || (!team.admin && step != 5)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = '';
      saved = '';
    });
    try {
      if (step == 3) {
        final d = cleanTitle(department.text);
        if (d.isNotEmpty) {
          if (d.length > 60) throw Exception('Use up to 60 characters.');
          if (groups.keys.any((k) => k.toLowerCase() == d.toLowerCase())) {
            throw Exception(
              'Already saved. Select this department from the list.',
            );
          }
          await team.saveTemplates({...groups, d: <String, List<String>>{}});
          if (!mounted) return;
          groups[d] = {};
          chooseDept(d);
          if (another) {
            saved = '$d saved. Add another department or continue.';
            return;
          }
        } else if (another || dept.isEmpty) {
          throw Exception('Enter or select a department.');
        }
        move(4);
        return;
      }
      if (step == 4) {
        final r = cleanTitle(title.text);
        if (!validTitle(r)) {
          throw Exception(
            'Enter a role name up to 60 characters. Super Admin is reserved.',
          );
        }
        if (groups[dept]!.keys.any(
          (k) => k != role && k.toLowerCase() == r.toLowerCase(),
        )) {
          throw Exception('This role already exists in $dept.');
        }
        if (!rights.contains('view')) {
          throw Exception('Select View or another permission first.');
        }
        final updated = {...groups[dept]!, r: rights.toList()};
        await team.saveTemplates({...groups, dept: updated});
        if (!mounted) return;
        groups[dept] = updated;
        chooseRole(another ? '' : r);
        if (another) {
          saved = '$r saved for $dept.';
          return;
        }
        if (widget.departments && !widget.firstRun) {
          finish();
        } else {
          move(5);
        }
        return;
      }
      final selected = groups[dept]?[role];
      if (selected == null) throw Exception('Choose a department and a role.');
      if (name.text.trim().isEmpty || !validEmail(email.text)) {
        throw Exception('Enter employee name and valid email.');
      }
      final employee = <String, dynamic>{
        'department': dept,
        'role': role,
        'rights': selected,
        'name': name.text.trim(),
        'login': email.text.trim().toLowerCase(),
      };
      final client = team;
      if (client is! CloudTeam)
        throw Exception('Connect to Supabase to add employees.');
      await client.provision(employee, temporary.text);
      temporary.clear();
      if (!mounted) return;
      saved = '${name.text.trim()} added to $dept as $role.';
      name.clear();
      email.clear();
      await team.load();
      if (mounted) finish();
    } catch (e) {
      if (mounted) {
        error = saved.isNotEmpty
            ? 'Employee added. Refresh your dashboard.'
            : e.toString().contains('23505')
            ? 'This email is already in use.'
            : e.toString().replaceFirst('Exception: ', '');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget input(TextEditingController c, String label) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      controller: c,
      decoration: InputDecoration(labelText: label),
    ),
  );
  @override
  Widget build(BuildContext context) {
    if (!team.canAddStaff || (!team.admin && step != 5)) {
      return const Scaffold(body: Center(child: Text('Super Admin only')));
    }
    return PopScope(
      canPop: !busy && step == 3 && !widget.firstRun,
      onPopInvokedWithResult: (p, _) {
        if (!p) back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: back),
          title: Text(
            ['Departments', 'Roles & access', 'Add employee'][step - 3],
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: AbsorbPointer(
                absorbing: busy,
                child: ListView(
                  shrinkWrap: widget.firstRun,
                  key: ValueKey('$step-$saved'),
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (saved.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Text(saved, style: type(15, color: teal)),
                      ),
                    if (step == 3) ...[
                      if (!widget.firstRun)
                        section(
                          context,
                          Icons.account_tree_outlined,
                          'Departments · ${groups.length}',
                        )
                      else
                        setupHeader(
                          3,
                          'Departments',
                          'Add departments for ${team.brand}. Choose one to set up roles.',
                        ),
                      input(department, 'New department name'),
                      OutlinedButton.icon(
                        onPressed: () => next(another: true),
                        icon: const Icon(Icons.add),
                        label: const Text('Add department'),
                      ),
                      const SizedBox(height: 12),
                      if(groups.isNotEmpty) const Text('Select a department to manage its roles.'),
                      for (final d in groups.keys)
                        Card(
                          color: Colors.white,
                          elevation: 0,
                          child: ListTile(
                            title: Text(d),
                            subtitle: Text(
                              groups[d]!.length == 1
                                  ? '1 role'
                                  : '${groups[d]!.length} roles',
                            ),
                            trailing: Icon(
                              dept == d
                                  ? Icons.check_circle
                                  : Icons.circle_outlined,
                              color: dept == d ? teal : muted,
                            ),
                            onTap: () => setState(() => chooseDept(d)),
                          ),
                        ),
                    ] else if (step == 4) ...[
                      if (!widget.firstRun)
                        section(
                          context,
                          Icons.shield_outlined,
                          'Roles in $dept',
                        )
                      else
                        setupHeader(
                          4,
                          'Roles in $dept',
                          'Name a role and tick its permissions. Changes apply to new assignments.',
                        ),
                      if (groups[dept]!.isNotEmpty) ...[
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final r in groups[dept]!.keys)
                              ChoiceChip(
                                label: Text(r),
                                selected: r == role,
                                onSelected: (yes) =>
                                    setState(() => chooseRole(yes ? r : '')),
                              ),
                          ],
                        ),
                        TextButton.icon(
                          onPressed: () => setState(() => chooseRole('')),
                          icon: const Icon(Icons.add),
                          label: const Text('New role'),
                        ),
                      ],
                      if (role.isEmpty)
                        input(title, 'Role name')
                      else
                        Text(role, style: heading),
                      PermissionList(rights, () => setState(() {})),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => next(another: true),
                        icon: const Icon(Icons.add),
                        label: const Text('Save & add another role'),
                      ),
                    ] else ...[
                      if (widget.firstRun)
                        setupHeader(
                          5,
                          'Employee details',
                          'Select a role for your new employee.',
                        ),
                      box(context, [
                        section(
                          context,
                          Icons.badge_outlined,
                          'Team assignment',
                        ),
                        if (!team.admin) ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(dept),
                          subtitle: const Text('Employee'),
                          trailing: const Icon(Icons.lock_outline),
                        ) else rolePicker(
                          'Department',
                          dept,
                          groups.keys.where((d) => groups[d]!.isNotEmpty),
                          (v) => setState(() => chooseDept(v)),
                        ),
                        if (team.admin && dept.isNotEmpty)
                          rolePicker(
                            'Role',
                            role,
                            groups[dept]!.keys,
                            (v) => setState(() => chooseRole(v)),
                          ),
                      ]),
                      const SizedBox(height:12),
                      box(context,[
                        section(context, Icons.person_outline,'Employee details'),
                        input(name, 'Employee name'),
                        input(email, 'Employee email'),
                        TextField(
                          controller: temporary,
                          obscureText: true,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: const InputDecoration(
                            labelText: 'Temporary password',
                            helperText: 'At least 12 characters',
                          ),
                        ),
                        const SizedBox(height:16),
                        section(
                          context,
                          Icons.shield_outlined,
                          'Role permissions',
                        ),
                        Text(
                          rights.isEmpty
                              ? 'Choose a saved role to see permissions.'
                              : rights.map((k) => grants[k]).join(' · '),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Share the temporary password privately. The employee verifies their email and sets a new password on first sign-in.',
                        ),
                      ]),
                    ],
                    const SizedBox(height: 12),
                    if (error.isNotEmpty)
                      Text(error, style: const TextStyle(color: red)),

                    FilledButton(
                      onPressed: busy ? null : next,
                      child: busy
                          ? spinner()
                          : step == 4 && widget.departments && !widget.firstRun
                          ? const Text('Save role')
                          : Text(
                              [
                                'Next',
                                'Save role & continue',
                                'Add employee',
                              ][step - 3],
                            ),
                    ),
                    if (widget.firstRun && step < 5)
                      TextButton(
                        onPressed: finish,
                        child: const Text('Set up team later'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}



