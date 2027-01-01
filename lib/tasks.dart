import 'lead_rules.dart';

enum Heat {
  hot('Hot'),
  warm('Warm'),
  cold('Cold');

  const Heat(this.label);
  String get window => switch (this) {
    Heat.hot => 'Within 30 days',
    Heat.warm => 'After 30 days, through 3 months',
    Heat.cold => 'After 3 months',
  };
  static Heat forStart(DateTime from, DateTime expected) {
    final day = DateTime(expected.year, expected.month, expected.day);
    if (!day.isAfter(DateTime(from.year, from.month, from.day + dayCutoff)))
      return Heat.hot;
    if (!day.isAfter(monthLimit(from, monthCutoff))) return Heat.warm;
    return Heat.cold;
  }

  final String label;
}

enum Activity {
  enquiry('New enquiry', 'Call client', 4),
  missed('No answer', 'Call again', 5),
  interested('Interested', 'Prepare quotation', 13),
  quoted('Quote sent', 'Check for reply', 24),
  waiting('Waiting for decision', 'Follow up', 36),
  visit('Site visit', 'Visit site', 24),
  confirmed('Confirmed', 'Plan job', 24),
  roofing('Roofing in progress', 'Check installation', 24),
  quality('Quality check', 'Inspect roof', 24),
  done('Project completed', 'Completed', 0),
  closed('Enquiry closed', 'Closed', 0),
  rejected('Not interested', 'Closed', 0);

  const Activity(this.label, this.action, this.hours);
  final String label, action;
  final int hours;
}

class Task {
  final Map<String, dynamic> extras;
  final int id;
  final String name, site, phone, project;
  final double area, rate, labour;
  bool get job =>
      stage == Activity.confirmed ||
      stage == Activity.roofing ||
      stage == Activity.quality;
  String get location => [site, project].where((s) => s.isNotEmpty).join(' · ');
  final Heat? heat;
  String get source => extras['source'] ?? 'Direct';
  String? get category => leadGroup(source, extras['b2b'] == true);
  String get categoryLabel => category == null
      ? source
      : 'Category $category · ${source == "Direct" ? "B2B" : source}'
            '${extras["b2b"] == true && !["B2B", "Direct"].contains(source) ? " · B2B" : ""}';
  static Heat? readHeat(Map<String, dynamic> m) {
    final start = DateTime.tryParse(m['extras']?['expectedStart'] ?? '');
    final from = DateTime.tryParse(m['received'] ?? '');
    if (start != null && from != null) return Heat.forStart(from, start);
    return Heat.values.where((h) => h.name == m['heat']).firstOrNull;
  }

  final Activity stage;
  final DateTime due;
  final DateTime? received, followed;
  DateTime? get enquiryDate {
    if (received != null) return received;
    if (history.isEmpty) return null;
    return DateTime.tryParse(history.last.split('  ·').first.trim());
  }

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
    this.extras = const {},
    this.heat,
    this.received,
    this.followed,
    this.phone = "",
    this.project = "",
    this.area = 0,
    this.rate = 85,
    this.labour = 300,
  });
  bool get open => stage.hours > 0;
  bool repeatedCall(DateTime now, String note) {
    if (followed == null) return false;
    final gap = now.difference(followed!);
    if (gap.isNegative || gap >= const Duration(minutes: 1)) return false;
    return note.trim().isEmpty ||
        (history.isNotEmpty && history.first.endsWith(' · ${note.trim()}'));
  }

  Task update(
    Activity next,
    DateTime now, {
    DateTime? at,
    bool? daily,
    String note = '',
    bool contacted = false,
    bool edit = false,
  }) {
    final when = at ?? now.add(Duration(hours: next.hours));
    final call = contacted && !(edit && repeatedCall(now, note));
    final detail = [
      if (edit && call) 'Followed up',
      if (note.trim().isNotEmpty) note.trim(),
    ].join(' · ');
    final log = !edit || stage != next || call ||
        (detail.isNotEmpty && !repeatedCall(now, note));
    return Task(
      id,
      name,
      site,
      next,
      when,
      daily ?? repeat,
      [
        if (log) '${now.toLocal().toString().substring(0, 16)}  ·  ${next.label}${detail.isEmpty ? "" : " · $detail"}',
        ...history,
      ],
      extras: extras,
      heat: heat,
      received: enquiryDate ?? now,
      followed: call ? now : followed,
      phone: phone,
      project: project,
      area: area,
      rate: rate,
      labour: labour,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'extras': extras,
    'received': enquiryDate?.toIso8601String(),
    'followed': followed?.toIso8601String(),
    'heat': heat?.name,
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
    extras: Map<String, dynamic>.from(m['extras'] ?? {}),
    received: DateTime.tryParse(m['received'] ?? ''),
    followed: DateTime.tryParse(m['followed'] ?? ''),
    heat: readHeat(m),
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
    queue.add((task:t, time:next, id:t.id*100));
  }
  int compare(Alert a, Alert b) => a.time.compareTo(b.time) != 0
      ? a.time.compareTo(b.time) : a.id.compareTo(b.id);
  queue.sort(compare);
  // Only the first capacity leads can contribute a repeat to this window.
  if(queue.length>capacity) queue.length=capacity;
  final first=queue.toList();
  for(final item in first){
    if(!item.task.repeat) continue;
    for(int i=1;i<capacity;i++){
      final time=item.time.add(Duration(days:i));
      if(first.length==capacity && time.isAfter(first.last.time))break;
      queue.add((task:item.task,time:time,id:item.id+i));
    }
  }
  queue.sort(compare);
  return queue.take(capacity).toList();
}

DateTime evening(DateTime day, [int hour = 18, int minute = 0]) =>
    DateTime(day.year, day.month, day.day, hour, minute);

List<Task> pendingFor(
  Iterable<Task> tasks,
  DateTime now, {
  bool eveningOnly = false,
  int hour = 18, int minute = 0,
}) {
  final end = eveningOnly
      ? evening(now, hour, minute)
      : DateTime(now.year, now.month, now.day + 1);
  return tasks.where((t) => t.open && t.due.isBefore(end)).toList()
    ..sort((a, b) => a.due.compareTo(b.due));
}

// Reserve slot 99 per enquiry for the next evening check.
List<Alert> schedule(List<Task> tasks, DateTime now, {int hour = 18, int minute = 0}) {
  final alerts = plan(tasks, now);
  if (hour == 0) return alerts;
  for (final t in tasks.where((t) => t.open)) {
    final check = evening(t.due.isAfter(now) ? t.due : now, hour, minute);
    if (!check.isAfter(now) || !t.due.isBefore(check)) continue;
    if (!t.repeat && t.due.isBefore(DateTime(now.year, now.month, now.day))) {
      continue;
    }
    if (alerts.any(
      (a) => a.task.id == t.id && a.time.isAtSameMomentAs(check),
    )) {
      continue;
    }
    alerts.add((task: t, time: check, id: t.id * 100 + 99));
  }
  alerts.sort((a, b) => a.time.compareTo(b.time));
  return alerts.take(60).toList();
}

