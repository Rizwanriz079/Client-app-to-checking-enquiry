enum Activity {
  enquiry('New enquiry', 'Call client', 4),
  missed('No answer', 'Call again', 5),
  interested('Interested', 'Prepare quotation', 13),
  quoted('Quote sent', 'Check for reply', 24),
  waiting('Waiting for decision', 'Follow up', 36),
  visit('Site visit', 'Visit site', 24),
  confirmed('Confirmed', 'Plan job', 24),
  roofing('Roofing in progress', 'Check installation', 24),
  done('Done', 'Completed', 0),
  rejected('Rejected', 'Closed', 0);

  const Activity(this.label, this.action, this.hours);
  final String label, action;
  final int hours;
}

class Task {
  final int id;
  final String name, site, phone, project;
  final double area, rate, labour;
  bool get job => stage == Activity.confirmed || stage == Activity.roofing;
  String get location => [site, project].where((s) => s.isNotEmpty).join(' · ');
  final Activity stage;
  final DateTime due;
  final bool repeat;
  final List<String> history;
  const Task(
    this.id,
    this.name,
    this.site,
    this.stage,
    this.due,
    this.repeat,
    this.history, {
    this.phone = "",
    this.project = "",
    this.area = 0,
    this.rate = 85,
    this.labour = 300,
  });
  bool get open => stage.hours > 0;
  Task update(
    Activity next,
    DateTime now, {
    DateTime? at,
    bool? daily,
    String note = '',
  }) {
    final when = at ?? now.add(Duration(hours: next.hours));
    return Task(
      id,
      name,
      site,
      next,
      when,
      daily ?? repeat,
      [
        '${now.toLocal().toString().substring(0, 16)}  ·  ${next.label}${note.isEmpty ? "" : " · $note"}',
        ...history,
      ],
      phone: phone,
      project: project,
      area: area,
      rate: rate,
      labour: labour,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'phone': phone,
    'project': project,
    'area': area,
    'rate': rate,
    'labour': labour,
    'name': name,
    'site': site,
    'stage': stage.name,
    'due': due.millisecondsSinceEpoch,
    'repeat': repeat,
    'history': history,
  };
  static Task read(Map<String, dynamic> m) => Task(
    m['id'],
    m['name'],
    m['site'],
    Activity.values.byName(m['stage']),
    DateTime.fromMillisecondsSinceEpoch(m['due']),
    m['repeat'],
    List<String>.from(m['history']),
    phone: m['phone'] ?? '',
    project: m['project'] ?? '',
    area: (m['area'] ?? 0).toDouble(),
    rate: (m['rate'] ?? 85).toDouble(),
    labour: (m['labour'] ?? 300).toDouble(),
  );
}

typedef Alert = ({Task task, DateTime time, int id});
List<Alert> plan(List<Task> tasks, DateTime now, {int capacity = 60}) {
  final queue = <Alert>[];
  for (final t in tasks.where((t) => t.open)) {
    var next = t.due;
    if (!next.isAfter(now)) {
      if (!t.repeat) continue;
      next = next.add(Duration(days: now.difference(next).inDays + 1));
    }
    for (int i = 0; i < (t.repeat ? capacity : 1); i++) {
      queue.add((
        task: t,
        time: next.add(Duration(days: i)),
        id: t.id * 100 + i,
      ));
    }
  }
  queue.sort(
    (a, b) => a.time.compareTo(b.time) != 0
        ? a.time.compareTo(b.time)
        : a.id.compareTo(b.id),
  );
  return queue.take(capacity).toList();
}
