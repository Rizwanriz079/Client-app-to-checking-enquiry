import 'dart:typed_data' show BytesBuilder;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' as rendering show ScrollCacheExtent;

import 'dart:math' show Random;

import 'package:supabase/supabase.dart' as sb;

import 'dart:async';

import 'pdf_native.dart' if (dart.library.js_interop) 'pdf_browser.dart';

import 'package:http/http.dart' as http;

import 'package:flutter/foundation.dart' show kIsWeb;

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:url_launcher/url_launcher.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:flutter/services.dart';

import 'alerts.dart';
import 'package:audioplayers/audioplayers.dart' as audio;
import 'package:app_settings/app_settings.dart';
import 'tasks.dart';
import 'lead_rules.dart';
part 'team.dart';
part 'modules.dart';
part 'broadcast.dart';
part 'team_setup.dart';
part 'cloud.dart';
part 'forms.dart';
part 'operations.dart';
part 'editor.dart';
part 'quotation.dart';
part 'document.dart';
part 'voice.dart';
part 'leads.dart';
part 'style.dart';
part 'launcher.dart';
part 'workspace.dart';
part 'preferences.dart';
part 'ashcrest.dart';

const teal = Color(0xff00665f);
String stamp(DateTime d) =>
    '${d.day}/${d.month}/${d.year} · ${d.hour.toString().padLeft(2, "0")}:${d.minute.toString().padLeft(2, "0")}';
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Look initial = Look.lagoon;
  try {
    final name = await SharedPreferencesAsync().getString('ridgeLook');
    initial = Look.values.where((l) => l.name == name).firstOrNull ?? initial;
  } catch (_) {
    /* Storage warnings are handled by Agenda. */
  }
  runApp(RidgeApp(initial: initial));
}

class Agenda extends StatefulWidget {
  final List<Task>? preview;
  final Team? team;
  final bool onboarding;
  final bool demo;
  const Agenda({
    super.key,
    this.preview,
    this.team,
    this.onboarding = false,
    this.demo = false,
  });
  @override
  State<Agenda> createState() => _AgendaState();
}

class _AgendaState extends State<Agenda> with WidgetsBindingObserver {
  bool? cardLayout;
  Future<void> changeLayout(bool value) async {
    setState(() => cardLayout = value);
    try {
      await store.setBool('cards.$teamRuleKey', value);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Layout changed for this session only')));
    }
  }
  Future<void> readLayout() async {
    try {
      final v = await store.getBool('cards.$teamRuleKey');
      if (mounted && cardLayout == null && v != null) setState(() => cardLayout = v);
    } catch (_) {}
  }
  final service = Reminders();
  audio.AudioPlayer? player;
  bool started = false, signingOut = false;
  bool get useAlerts => widget.preview == null || widget.team != null;
  Future<String?> startAlerts() async {
    if (started || kIsWeb) return null;
    final payload = await service.start(tap);
    started = true;
    return payload;
  }
  String? lastPopup;
  Rules rules = Rules();
  DateTimeRange? period;
  bool byReminder = false;
  List<Task> get dated => period == null
      ? tasks
      : tasks
            .where(
              (t) =>
                  inPeriod(byReminder ? t.due : t.enquiryDate, period!) &&
                  (!byReminder || t.open),
            )
            .toList();
  void dateFilter(DateTimeRange? range, bool due) => setState(() {
    period = range;
    byReminder = due;
    filter = null;
  });
  String get teamRuleKey =>
      "rules-${widget.team?.state['cid']}-${widget.team?.state['uid']}";
  Future<void> restoreRules() async {
    try {
      final raw = await store.getString(teamRuleKey);
      if (mounted && raw != null) {
        setState(() => rules = Rules(jsonDecode(raw)));
      }
    } catch (_) {}
    if (!mounted) return;
    await refresh(ask:true);
    if (mounted && !openedAlert) await showPending();
  }

  List<Task> get reminderTasks {
    final team = widget.team;
    if (team == null) return tasks;
    final own = {for (final r in team.activeRows)
      if(r['_owner']==null || r['_owner']==team.state['uid']) r['id']};
    return tasks.where((t)=>own.contains(t.id)).toList();
  }
  String? lastSchedule;
  bool openedAlert = false;
  Future<void> applyRules(Rules value) async {
    if (widget.team != null) {
      await store.setString(teamRuleKey, jsonEncode(value.values));
    }
    if (widget.preview == null) {
      await store.setString('reminderRules', jsonEncode(value.values));
    }
    if (!mounted) return;
    setState(() {
      rules = value;
      checkedEvening = null;
    });
    if (useAlerts) await refresh();
  }

  late final store = SharedPreferencesAsync();
  List<Task> tasks = [];
  bool ready = false, allowed = false;
  String issue = '';
  Timer? timer, syncTimer;
  CloudTeam? get cloud =>
      widget.team is CloudTeam ? widget.team as CloudTeam : null;
  String syncStatus = 'Connecting';
  bool syncing = false, live = false;
  Future<void> syncTeam() async {
    if (!mounted ||
        cloud == null ||
        syncing ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    syncing = true;
    try {
      final next = await cloud!.call('state');
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final old = tasks.map((t) => t.id).toSet();
      cloud!.state = next;
      setState(() {
        tasks = cloud!.leads;
        if (!cloud!.quotes && tab == 3) tab = 1;
        syncStatus = live ? 'Live' : 'Updated · retrying live';
      });
      unawaited(refresh());
      if (tasks.any((t) => !old.contains(t.id))) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('New lead available')));
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          syncStatus = 'Sync failed · retry';
          if (err is sb.PostgrestException &&
              err.message.contains('No active employee')) {
            tasks = [];
            cloud!.state['tasks'] = [];
            cloud!.state['rights'] = [];
            unawaited(refresh());
          }
        });
      }
    } finally {
      syncing = false;
    }
  }

  Future<void> chain = Future.value();
  @override
  void initState() {
    super.initState();
    readLayout();
    WidgetsBinding.instance.addObserver(this);
    if (widget.onboarding) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) accounts();
      });
    }
    cloud?.subscribe(syncTeam, (v) {
      if (mounted) {
        setState(() {
          live = v;
          syncStatus = v ? 'Live' : 'Reconnecting';
        });
        if (v) syncTeam();
      }
    });
    if (cloud != null) {
      syncTimer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => syncTeam(),
      );
    }

    timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
      checkTime();
    });
    if (widget.preview == null) {
      load();
    } else {
      tasks = widget.preview!;
      ready = allowed = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => widget.team != null ? restoreRules() : showPending(),
      );
    }
  }

  @override
  void dispose() {
    player?.dispose();
    query.dispose();
    timer?.cancel();
    syncTimer?.cancel();
    cloud?.db.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && ready) {
      if (useAlerts) refresh();
      checkTime();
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
    try {
      lastPopup = await store.getString('lastPopup');
      rules = Rules(jsonDecode(await store.getString('reminderRules') ?? '{}'));
    } catch (_) {
      rules = Rules();
    }
    String? payload;
    try {
      if (!kIsWeb) payload = await startAlerts();
    } catch (_) {
      issue = 'Could not start alerts. Restart to retry.';
    }
    if (!mounted) return;
    setState(() => ready = true);
    if (payload != null) {
      tap(payload);
    } else {
      showPending(automatic: true);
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
                ? t.update(
                    t.stage,
                    now,
                    at: now.add(const Duration(days: 1)),
                    note: 'Followed up',
                    contacted: true,
                  )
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

  Future<void> refresh({bool ask = false, AlertTone? test}) {
    if (kIsWeb || !useAlerts) {
      allowed = true;
      return Future.value();
    }
    chain = chain.then((_) async {
      if (!mounted || signingOut) return;
      var operation = 'start reminders';
      try {
        final payload = await startAlerts();
        if (mounted && payload != null) {
          openedAlert = true;
          tap(payload);
        }
        operation = 'check notification permission';
        allowed = await service.enabled(ask: ask);
        if (!allowed) {
          lastSchedule = null;
          setStateIfActive('Notifications are off. Tap to allow reminders.');
          return;
        }
        if (test!=null) {
          operation = 'send the test notification';
          await service.test(test);
        }
        operation = 'schedule reminders';
        final own = reminderTasks;
        final now = DateTime.now();
        final key = jsonEncode([rules.tone.name,rules.hour,rules.minute,now.millisecondsSinceEpoch ~/ 60000,
          for(final t in own) [t.id,t.name,t.site,t.due.millisecondsSinceEpoch,t.repeat,t.stage.name]]);
        if (!ask && lastSchedule == key && !issue.startsWith('Could not')) return;
        final scheduled = await service.sync(own, tone:rules.tone, hour: rules.hour, minute: rules.minute);
        lastSchedule = key;
        issue = own.any((t) => t.open && (t.repeat || t.due.isAfter(now)) && !scheduled.contains(t.id))
            ? 'Only the next 60 alerts fit. Reopen regularly to refill.'
            : '';
      } catch (e) {
        final code = e is PlatformException ? ' (${e.code})' : '';
        issue = 'Could not $operation$code. Tap to retry.';
      }
      if (mounted) setState(() {});
    });
    return chain;
  }

  void setStateIfActive(String message){
    if(mounted) setState(()=>issue=message);
  }
  Future<void> accounts() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Accounts(
          session: widget.team,
          openRecord: (t) async {
            if (tab == 3) navigate(1);
            await edit(t);
          },
        ),
      ),
    );
    if (mounted && widget.team != null) {
      setState(() {
        tasks = widget.team!.leads;
        if (cloud?.quotes == false && tab == 3) tab = 1;
      });
      await refresh();
    }
  }

  Future<void> bin() async {
    final t = widget.team;
    if (t == null || !t.admin) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => RecyclePage(t)),
    );
    if (mounted) {
      setState(() => tasks = t.leads);
      await refresh();
    }
  }

  Future<void> edit([Task? t]) async {
    final team = widget.team;
    if (team != null && !team.can(t == null ? 'create' : 'edit')) {
      if (t != null) {
        await showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(t.name),
            content: SingleChildScrollView(
              child: Text(
                [t.phone, t.location, t.stage.label, ...t.history].join('\n'),
              ),
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Create permission required')),
        );
      }
      return;
    }
    if (tab == 3 && t != null && cloud?.quotes != false) {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => Quotation(
            client: t,
            team: cloud,
            brand: widget.team?.brand ?? 'Ashcrest Roofing',
            save: saveTask,
            quoteHours: rules.quoteHours,
          ),
        ),
      );
      return;
    }
    bool quotation = false;
    final next = await showModalBottomSheet<Task>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 960),
      backgroundColor: lookOf(context).paper,
      builder: (context) => Editor(
        team: cloud,
        quote: tab == 3,
        rules: rules,
        openQuote: t == null || cloud?.quotes == false
            ? null
            : () {
                quotation = true;
                Navigator.pop(context);
              },
        task: t,
        allowArchive: team?.admin == true,
        id:
            t?.id ??
            (team != null
                ? DateTime.now().microsecondsSinceEpoch % 19999999 + 1
                : tasks.isEmpty
                ? 1
                : tasks.map((x) => x.id).reduce((a, b) => a > b ? a : b) + 1),
      ),
    );
    if (quotation && mounted && t != null) {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => Quotation(
            client: t,
            team: cloud,
            brand: widget.team?.brand ?? 'Ashcrest Roofing',
            save: saveTask,
            quoteHours: rules.quoteHours,
          ),
        ),
      );
      return;
    }
    if (next == null || !mounted) return;
    if (await saveTask(next) && mounted && tab == 3 && t == null) {
      await edit(next);
    }
  }

  Future<bool> saveTask(Task next) async {
    final list = [next, ...tasks.where((x) => x.id != next.id)];
    try {
      if (widget.preview == null) {
        await store.setString('tasks', jsonEncode(list));
      } else if (widget.team != null) {
        await widget.team!.save(next);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Not saved. Check access or refresh records.'),
          ),
        );
      }
      return false;
    }
    if (!mounted) return false;
    setState(() {
      tasks = widget.team?.leads ?? list;
      if (period != null && !dated.contains(next)) period = null;
      filter = null;
      if (!next.open) {
        tab = 1;
      } else if (tab == 0) {
        day = DateUtils.dateOnly(next.due);
      }
      query.clear();
    });
    if (useAlerts) await refresh(ask: !allowed && next.open);
    return true;
  }

  int tab = 1;
  Heat? filter;
  bool showing = false;
  DateTime lastCheck = DateTime.now();
  DateTime? checkedEvening;
  void redraw() => setState(() {});
  void pickDate(DateTime value) => setState(() => day = value);
  void choose(Heat? h) => setState(() => filter = h);
  void navigate(int i) => setState(() {
    tab = i;
    period = null;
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
        : (tab == 1 ? dated : tasks).where((t) {
            final s =
                '${t.name} ${t.site} ${t.phone} ${t.project} ${t.categoryLabel} ${t.extras["businessName"] ?? ""} ${t.extras["b2b"] == true ? "B2B" : ""}'
                    .toLowerCase();
            return s.contains(query.text.trim().toLowerCase()) &&
                (tab == 1 && (filter == null || t.heat == filter) ||
                    tab == 3 && (t.open || t.area > 0) ||
                    tab == 4 && (t.job || t.stage == Activity.done));
          }).toList();
    final wide =
        MediaQuery.sizeOf(context).width >= 980 &&
        MediaQuery.textScalerOf(context).scale(14) <= 18;
    final body = workspace(items, now, wide, count);
    if (widget.team?.can("view") == false) {
      return Scaffold(
        body: Center(
          child: TextButton(onPressed: accounts, child: const Text('Account')),
        ),
      );
    }
    return body;
  }
}

const heading = TextStyle(
  fontSize: 22,
  fontWeight: FontWeight.w700,
  letterSpacing: -.6,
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



