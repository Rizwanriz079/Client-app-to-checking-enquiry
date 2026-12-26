import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:url_launcher/url_launcher.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:flutter/services.dart';

import 'alerts.dart';
import 'tasks.dart';
part 'editor.dart';
part 'quotation.dart';
part 'voice.dart';
part 'leads.dart';

const teal = Color(0xff00665f);
String stamp(DateTime d) =>
    '${d.day}/${d.month}/${d.year} · ${d.hour.toString().padLeft(2, "0")}:${d.minute.toString().padLeft(2, "0")}';
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Ridge',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: teal)
            .copyWith(primary: teal),
        scaffoldBackgroundColor: Colors.white,
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
      ),
      home: const Agenda(),
    ),
  );
}

class Agenda extends StatefulWidget {
  final List<Task>? preview;
  const Agenda({super.key, this.preview});
  @override
  State<Agenda> createState() => _AgendaState();
}

class _AgendaState extends State<Agenda> with WidgetsBindingObserver {
  final service = Reminders();
  late final store = SharedPreferencesAsync();
  List<Task> tasks = [];
  bool ready = false, allowed = false;
  String issue = '';
  Timer? timer;
  Future<void> chain = Future.value();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
      checkTime();
    });
    if (widget.preview == null) {
      load();
    } else {
      tasks = widget.preview!;
      ready = allowed = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => showPending());
    }
  }

  @override
  void dispose() {
    query.dispose();
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && ready) {
      if (widget.preview == null) refresh();
      if (wasHidden) {
        wasHidden = false;
        showPending();
      } else {
        checkTime();
      }
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      wasHidden = true;
    }
  }

  Future<void> load() async {
    try {
      final raw = await store.getString('tasks') ?? '[]';
      tasks = (jsonDecode(raw) as List).map((x) => Task.read(x)).toList();
    } catch (_) {
      setState(() => issue = 'Unable to read saved clients. Restart to retry.');
      return;
    }
    String? payload;
    try {
      if (!kIsWeb) payload = await service.start(tap);
    } catch (_) {
      issue = 'Could not start alerts. Restart to retry.';
    }
    if (!mounted) return;
    setState(() => ready = true);
    if (payload != null) {
      tap(payload);
    } else {
      showPending();
    }
    await refresh();
  }

  void tap(String? p) {
    final id = int.tryParse(p?.split('|').first ?? '');
    for (final t in tasks) {
      if (t.id == id && mounted) {
        if (!t.open) return;
        final action = p!.split('|').last;
        if (action == 'call') {
          contact(context, t);
          return;
        }
        if (action == 'later' || action == 'done') {
          if (!p.startsWith(
            '${t.id}|${t.due.millisecondsSinceEpoch}|${t.stage.name}|',
          )) {
            edit(t);
            return;
          }
          final now = DateTime.now();
          saveTask(
            action == 'done'
                ? t.update(Activity.done, now)
                : t.update(
                    t.stage,
                    now,
                    at: now.add(const Duration(hours: 4)),
                    note: 'Snoozed 4 hours',
                  ),
          );
          return;
        }
        edit(t);
        return;
      }
    }
  }

  Future<void> refresh({bool ask = false, bool test = false}) {
    if (kIsWeb) {
      allowed = true;
      return Future.value();
    }
    chain = chain.then((_) async {
      try {
        allowed = await service.enabled(ask: ask);
        await service.sync(tasks);
        if (test && allowed) await service.test();
        issue =
            plan(
                  tasks,
                  DateTime.now(),
                  capacity: 61,
                ).take(60).map((a) => a.task.id).toSet().length <
                tasks
                    .where(
                      (t) =>
                          t.open && (t.repeat || t.due.isAfter(DateTime.now())),
                    )
                    .length
            ? 'Only the next 60 alerts fit. Reopen regularly to refill.'
            : '';
      } catch (e) {
        issue = 'Alerts unavailable. Check notification settings and retry.';
      }
      if (mounted) setState(() {});
    });
    return chain;
  }

  Future<void> edit([Task? t]) async {
    if (tab == 3 && t != null) {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => Quotation(client: t, save: saveTask),
        ),
      );
      return;
    }
    final next = await showModalBottomSheet<Task>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (context) => Editor(
        quote: tab == 3,
        task: t,
        id:
            t?.id ??
            (tasks.isEmpty
                ? 1
                : tasks.map((x) => x.id).reduce((a, b) => a > b ? a : b) + 1),
      ),
    );
    if (next == null || !mounted) return;
    await saveTask(next);
  }

  Future<bool> saveTask(Task next) async {
    final list = [next, ...tasks.where((x) => x.id != next.id)];
    try {
      if (widget.preview == null) {
        await store.setString('tasks', jsonEncode(list));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Not saved. Please try again.')),
        );
      }
      return false;
    }
    if (!mounted) return false;
    setState(() {
      tasks = list;
      filter = null;
      if (!next.open) {
        tab = 1;
      } else if (tab == 0) {
        day = DateUtils.dateOnly(next.due);
      }
      query.clear();
    });
    if (widget.preview == null) await refresh(ask: !allowed && next.open);
    return true;
  }

  int tab = 1;
  Heat? filter;
  bool showing = false, wasHidden = false;
  DateTime lastCheck = DateTime.now();
  DateTime? checkedEvening;
  void choose(Heat? h) => setState(() => filter = h);
  void navigate(int i) => setState(() {
    tab = i;
    query.clear();
    filter = null;
    day = DateUtils.dateOnly(DateTime.now());
  });
  DateTime day = DateUtils.dateOnly(DateTime.now());
  final query = TextEditingController();
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now(), today = DateUtils.dateOnly(now);
    final active = tasks.where((t) => t.open).toList()
      ..sort((a, b) => a.due.compareTo(b.due));
    final due = active
        .where(
          (t) =>
              DateUtils.isSameDay(t.due, day) ||
              (day == today && t.due.isBefore(today)),
        )
        .toList();
    final count = due.where((t) => t.due.isBefore(now)).length;
    final items = tab == 0
        ? due
        : tasks.where((t) {
            final s = '${t.name} ${t.site} ${t.phone} ${t.project}'
                .toLowerCase();
            return s.contains(query.text.trim().toLowerCase()) &&
                (tab == 1 && (filter == null || t.heat == filter) ||
                    tab == 3 && (t.open || t.area > 0) ||
                    tab == 4 && (t.job || t.stage == Activity.done));
          }).toList();
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final dates = List.generate(
      5,
      (i) => DateTime(day.year, day.month, day.day + i - 2),
    );
    Widget nav(int i, String label, IconData icon) => Expanded(
      child: InkWell(
        onTap: () => setState(() {
          tab = i;
          query.clear();
          day = today;
        }),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: i == tab ? teal : Colors.blueGrey.shade800),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: i == tab ? teal : Colors.black87,
                  fontSize: 12,
                ),
              ),
              Container(
                margin: const EdgeInsets.only(top: 5),
                height: 3,
                width: 30,
                color: i == tab ? teal : Colors.transparent,
              ),
            ],
          ),
        ),
      ),
    );
    final header = Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 18, 0),
      height: (MediaQuery.sizeOf(context).width * .81).clamp(243.0, 390.0),
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: AssetImage('assets/kerala.png'),
          fit: BoxFit.cover,
          alignment: Alignment(.55, 0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.roofing, size: 30, color: teal),
              const Text(
                'Ridge',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 23,
                  letterSpacing: -1,
                ),
              ),
              const Spacer(),
              if (!kIsWeb)
                IconButton.filledTonal(
                  tooltip: 'Test sound',
                  onPressed: () => refresh(ask: true, test: true),
                  icon: const Icon(Icons.volume_up_outlined),
                ),
            ],
          ),
          const Text(
            'My day',
            style: TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w900,
              height: 1.15,
              letterSpacing: -1.6,
            ),
          ),
          InkWell(
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: day,
                firstDate: DateTime(2000),
                lastDate: DateTime(2200),
              );
              if (d != null) setState(() => day = d);
            },
            child: Text(
              '${week[day.weekday - 1]}, ${day.day} ${months[day.month - 1]}',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    return Scaffold(
      bottomNavigationBar: wide
          ? null
          : SafeArea(
              top: false,
              child: Material(
                color: Colors.white,
                elevation: 12,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(25),
                ),
                child: Row(
                  children: [
                    nav(0, 'Today', Icons.calendar_today_outlined),
                    nav(1, 'Leads', Icons.people_outline),
                    IconButton.filled(
                      tooltip: 'New enquiry',
                      style: IconButton.styleFrom(
                        backgroundColor: teal,
                        padding: const EdgeInsets.all(13),
                      ),
                      onPressed: ready ? () => edit() : null,
                      icon: const Icon(Icons.add, size: 29),
                    ),
                    nav(3, 'Quotes', Icons.description_outlined),
                    nav(4, 'Jobs', Icons.engineering_outlined),
                  ],
                ),
              ),
            ),
      body: SafeArea(
        bottom: false,
        child: Row(
          children: [
            if (wide) desktopNav(),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: wide && tab != 0 ? 1080 : 620,
                  ),
                  child: ListView(
                    key: ValueKey(tab),
                    children: [
                      if (tab == 0)
                        Stack(
                          children: [
                            header,
                            Positioned(
                              bottom: -1,
                              left: 0,
                              right: 0,
                              child: Container(
                                height: 28,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(34),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (tab == 0) ...[
                              Row(
                                children: [
                                  for (final d in dates)
                                    Expanded(
                                      child: TextButton(
                                        style: TextButton.styleFrom(
                                          backgroundColor: d == day
                                              ? teal
                                              : Colors.white,
                                          foregroundColor: d == day
                                              ? Colors.white
                                              : Colors.black87,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              18,
                                            ),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                        ),
                                        onPressed: () =>
                                            setState(() => day = d),
                                        child: Column(
                                          children: [
                                            Text(
                                              week[d.weekday - 1].substring(
                                                0,
                                                3,
                                              ),
                                            ),
                                            Text(
                                              '${d.day}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 21,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 22),
                              Row(
                                children: [
                                  const Expanded(
                                    child: Text('Follow-ups', style: heading),
                                  ),
                                  if (count > 0)
                                    Text(
                                      '$count overdue',
                                      style: const TextStyle(
                                        color: Colors.red,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                ],
                              ),
                            ] else ...[
                              const SizedBox(height: 18),
                              Text(
                                '${['', 'Leads', '', 'Quotes', 'Jobs'][tab]} · ${items.length}',
                                style: heading,
                              ),
                              const SizedBox(height: 14),
                              TextField(
                                controller: query,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  hintText: 'Search name, phone or location',
                                  prefixIcon: const Icon(Icons.search),
                                  suffixIcon: Mic(
                                    onText: (v) =>
                                        setState(() => query.text = v),
                                  ),
                                ),
                              ),
                            ],
                            if (tab == 1) filters(),
                            if (!ready && issue.isEmpty)
                              const LinearProgressIndicator(),
                            if (issue.isNotEmpty || ready && !allowed)
                              ListTile(
                                title: Text(
                                  issue.isEmpty ? 'Enable reminders' : issue,
                                ),
                                onTap: () => refresh(ask: true),
                                trailing: const Icon(
                                  Icons.notifications_outlined,
                                ),
                              ),
                            if (items.isEmpty && ready)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 32,
                                ),
                                child: Text(
                                  tab == 0
                                      ? 'No follow-ups due. Tap + to add an enquiry.'
                                      : tab == 3
                                      ? 'Tap + to add an enquiry, then select a client here.'
                                      : tab == 4
                                      ? 'Confirmed and completed work appears here.'
                                      : 'No clients found.',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            if (wide && tab != 0)
                              LayoutBuilder(
                                builder: (_, box) => Wrap(
                                  spacing: 14,
                                  children: [
                                    for (final t in items)
                                      SizedBox(
                                        width: box.maxWidth >= 760
                                            ? (box.maxWidth - 14) / 2
                                            : box.maxWidth,
                                        child: clientCard(t, now),
                                      ),
                                  ],
                                ),
                              )
                            else
                              for (final t in items) clientCard(t, now),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget clientCard(Task t, DateTime now) {
    final lateTask = t.open && t.due.isBefore(now);
    final visit = t.stage == Activity.visit;
    final subtitle = tab == 0
        ? '${t.stage.label} · ${lateTask && !DateUtils.isSameDay(t.due, now) ? stamp(t.due) : clockText(t.due)}'
        : tab == 3 && t.area > 0
        ? '${t.area} sq ft · ${rupees(t.area * (t.rate + t.labour))}'
        : '${t.stage.label} · ${t.location}';
    return Container(
      margin: const EdgeInsets.only(top: 13),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: lateTask ? const Color(0xffffebe6) : Colors.white,
        border: Border.all(
          color: lateTask ? Colors.transparent : const Color(0xffdfe5e4),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 5,
          ),
          onTap: () => edit(t),
          leading: Icon(
            lateTask
                ? Icons.schedule
                : visit
                ? Icons.location_on_outlined
                : Icons.person_outline,
            color: lateTask ? Colors.red : teal,
            size: 29,
          ),
          title: Text(
            t.name,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(subtitle),
              if (tab == 1)
                Text(
                  t.heat?.label ?? 'Unrated',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: switch (t.heat) {
                      Heat.hot => const Color(0xffb73022),
                      Heat.warm => const Color(0xff885000),
                      Heat.cold => const Color(0xff20619c),
                      null => Colors.blueGrey,
                    },
                  ),
                ),
            ],
          ),
          trailing: IconButton.filled(
            onPressed: () =>
                tab == 3 ? edit(t) : contact(context, t, map: visit),
            tooltip: tab == 3
                ? 'Open quotation'
                : visit
                ? 'Directions'
                : 'Call',
            style: IconButton.styleFrom(
              backgroundColor: visit ? const Color(0xffe0f3ef) : teal,
            ),
            icon: Icon(
              tab == 3
                  ? Icons.description_outlined
                  : visit
                  ? Icons.near_me
                  : Icons.phone,
              color: visit ? teal : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

const heading = TextStyle(
  fontSize: 26,
  fontWeight: FontWeight.w900,
  letterSpacing: -.8,
);
const week = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
String clockText(DateTime d) =>
    '${d.hour % 12 == 0 ? 12 : d.hour % 12}:${d.minute.toString().padLeft(2, "0")} ${d.hour < 12 ? "AM" : "PM"}';
Future<void> contact(BuildContext context, Task t, {bool map = false}) async {
  final raw = map ? t.site : t.phone.replaceAll(RegExp(r'[^+0-9]'), '');
  if (raw.isNotEmpty) {
    try {
      if (await launchUrl(
        map
            ? Uri.https('www.google.com', '/maps/search/', {
                'api': '1',
                'query': raw,
              })
            : Uri(scheme: 'tel', path: raw),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {}
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          raw.isEmpty
              ? 'Open client details to add a ${map ? "location" : "phone number"}.'
              : 'Unable to open this action.',
        ),
      ),
    );
  }
}
