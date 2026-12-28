part of 'main.dart';

const scopes = [
  'Roofing only',
  'Roofing + installation',
  'Roofing + fabrication + installation',
];
int scopeOf(dynamic v) => [1, 2, 3].contains(v) ? v as int : 1;
Data designFor(Data config, int scope) => {
  'label': scopes[scope - 1],
  'title': 'QUOTATION',
  'intro': '',
  'closing': 'Regards,',
  'terms': 'Final price is subject to site measurements.',
  'rates': true,
  ...?config['templates']?['$scope'] as Map<String, dynamic>?,
};
List<Data> inspectors(Team t) => List<Data>.from(t.state['users'] ?? [])
    .where(
      (u) =>
          u['active'] != 0 &&
          u['active'] != false &&
          (u['role'] == 'Super Admin' ||
              ['team', 'edit', 'view'].every(readRights(u).contains)),
    )
    .toList();
String inspectorName(Team t, int? id) =>
    inspectors(t).where((u) => u['id'] == id).firstOrNull?['name'] ??
    'Lead owner';
Widget inspectorField(Team t, int? id, ValueChanged<int?> change) {
  final users = inspectors(t);
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: DropdownButtonFormField<int>(
      key: ValueKey('qc-$id'),
      isExpanded: true,
      initialValue: users.any((u) => u['id'] == id) ? id : 0,
      decoration: const InputDecoration(
        labelText: 'QC inspector',
        helperText: 'Active staff with access to edit all leads.',
        helperMaxLines: 2,
      ),
      items: [
        const DropdownMenuItem(value: 0, child: Text('Lead owner')),
        for (final u in users)
          DropdownMenuItem<int>(value: u['id'], child: Text(u['name'])),
      ],
      onChanged: (v) => change(v == 0 ? null : v),
    ),
  );
}

class TemplateEditor extends StatefulWidget {
  final Data config;
  final String brand;
  const TemplateEditor(this.config, this.brand, {super.key});
  @override
  State<TemplateEditor> createState() => _Templates();
}

class _Templates extends State<TemplateEditor> {
  late int scope = scopeOf(widget.config['default']);
  late int preferred = scope;
  late final drafts = {
    for (int i = 1; i <= 3; i++) i: designFor(widget.config, i),
  };
  final form = GlobalKey<FormState>();
  @override
  Widget build(BuildContext context) {
    final d = drafts[scope]!;
    double amount(String key, double fallback) =>
        double.tryParse('${d[key]}') ?? fallback;
    final sample = Estimate(
      Task(
        1,
        'Sample customer',
        '',
        Activity.enquiry,
        DateTime.now(),
        false,
        [],
        area: 400,
        rate: amount('sheets', 80),
        labour: amount('install', 100),
        extras: {
          'scope': scope,
          'design': d,
          'fabrication': amount('fabrication', 200),
          'company': widget.brand,
        },
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Quotation templates')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Form(
                key: form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<int>(
                      initialValue: scope,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Package'),
                      items: [
                        for (var i = 1; i <= 3; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text(
                              scopes[i - 1],
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null && form.currentState!.validate()) {
                          setState(() => scope = v);
                        } else {
                          form.currentState!.reset();
                        }
                      },
                    ),
                    CheckboxListTile(
                      value: preferred == scope,
                      onChanged: (_) => setState(() => preferred = scope),
                      title: const Text('Default for new quotations'),
                    ),
                    for (final item in [
                      ('label', 'Template name'),
                      ('title', 'Heading'),
                      ('intro', 'Introduction'),
                      ('sheets', 'Sheets'),
                      if (scope >= 2) ('install', 'Installation'),
                      if (scope == 3) ('fabrication', 'Fabrication'),
                      ('terms', 'Terms, warranty & validity'),
                      ('closing', 'Closing'),
                    ])
                      Builder(
                        builder: (_) {
                          final numeric = [
                            'sheets',
                            'install',
                            'fabrication',
                          ].contains(item.$1);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: TextFormField(
                              key: ValueKey('$scope-${item.$1}'),
                              initialValue: d[item.$1]?.toString() ?? '',
                              maxLines: numeric ? 1 : null,
                              keyboardType: numeric
                                  ? const TextInputType.numberWithOptions(
                                      decimal: true,
                                    )
                                  : TextInputType.multiline,
                              decoration: InputDecoration(
                                labelText:
                                    item.$2 + (numeric ? ' · ₹/sq ft' : ''),
                                hintText: numeric ? 'Use product rate' : null,
                              ),
                              validator: (v) {
                                if (['label', 'title'].contains(item.$1) &&
                                    v!.trim().isEmpty)
                                  return 'Required';
                                if (numeric &&
                                    v!.isNotEmpty &&
                                    (!RegExp(r'^\d+(\.\d{1,2})?$')
                                            .hasMatch(v) ||
                                        double.parse(v) <= 0))
                                  return 'Enter a positive rate';
                                return null;
                              },
                              onChanged: (v) =>
                                  setState(() => d[item.$1] = v.trim()),
                            ),
                          );
                        },
                      ),
                    SwitchListTile(
                      title: const Text('Show unit rates'),
                      value: d['rates'] != false,
                      onChanged: (v) => setState(() => d['rates'] = v),
                    ),
                    const Text('Preview · 400 sq ft', style: heading),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(sample.message.replaceAll('*', '')),
                      ),
                    ),
                    FilledButton(
                      onPressed: () {
                        if (form.currentState!.validate())
                          Navigator.pop(context, <String, dynamic>{
                            ...widget.config,
                            'default': preferred,
                            'templates': {
                              for (final i in drafts.keys) '$i': drafts[i],
                            },
                          });
                      },
                      child: const Text('Apply to company form'),
                    ),
                    const Center(
                      child: Text(
                        'Save Company settings to keep your changes.',
                      ),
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
