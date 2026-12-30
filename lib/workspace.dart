part of 'main.dart';

const pages = [
  (0, 'Today', Icons.calendar_today_outlined),
  (1, 'Leads', Icons.people_alt_outlined),
  (3, 'Quotes', Icons.description_outlined),
  (4, 'Works', Icons.work_outline),
];
String brief(DateTime d) => '${d.day} ${months[d.month - 1]}';
Color priority(Heat? h) => switch (h) {
  Heat.hot => red,
  Heat.warm => const Color(0xff945400),
  Heat.cold => const Color(0xff225da9),
  null => muted,
};
Widget tag(String value, Color c) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
  decoration: panel(color: Color.lerp(Colors.white, c, .095)!, radius: 8),
  child: Text(
    value,
    style: type(12, color: c, weight: FontWeight.w600),
  ),
);
Widget reminderDialog(
  BuildContext ctx,
  List<Task> list,
  DateTime now,
  bool eveningCheck,
  List<Task> tomorrow,
  List<Task> finished,
) {
  final late = list.where((t) => t.due.isBefore(now)).toList();
  final upcoming = list.where((t) => !t.due.isBefore(now)).toList();
  Widget item(Task t, Color color, {bool done = false}) {
    final d = done ? t.followed! : t.due;
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        borderRadius: BorderRadius.circular(13),
        color: Color.lerp(Colors.white, color, .07),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 4,
          ),
          title: Text(t.name, style: type(15, weight: FontWeight.w600)),
          subtitle: Text(
            '${done ? "Followed up" : t.stage.action} · ${brief(d)} · ${clockText(d)}',
            style: type(13, color: color),
          ),
          trailing: Icon(
            done ? Icons.check_circle_outline : Icons.chevron_right,
            color: color,
          ),
          onTap: () => Navigator.pop(ctx, t),
        ),
      ),
    );
  }

  return Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
    backgroundColor: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    clipBehavior: Clip.antiAlias,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 450),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 17, 6, 17),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xffa51e35), Color(0xffdf3542)],
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.notifications_active_outlined,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${eveningCheck ? "Still pending" : "Daily reminders"} · ${list.length}',
                          style: type(
                            18,
                            color: Colors.white,
                            weight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${late.length} overdue  ·  ${finished.length} followed up',
                          style: type(12, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final group in [
                    ('Overdue', late, red),
                    ('Today', upcoming, const Color(0xff98510b)),
                  ])
                    if (group.$2.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          group.$1,
                          style: type(
                            14,
                            color: group.$3,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                      for (final t in group.$2) item(t, group.$3),
                    ],
                  if (list.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(14),
                      child: Text('No pending follow-ups today.'),
                    ),
                  if (tomorrow.isNotEmpty)
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text('Tomorrow · ${tomorrow.length}'),
                      children: [
                        for (final t in tomorrow)
                          item(t, const Color(0xff2856a0)),
                      ],
                    ),
                  if (finished.isNotEmpty)
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text(
                        'Completed · ${finished.length}',
                        style: type(15, color: teal),
                      ),
                      children: [
                        for (final t in finished) item(t, teal, done: true),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

extension _Workspace on _AgendaState {
  Look get look => lookOf(context);
  Widget brand({bool inverse = false}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const AshMark(36),
      const SizedBox(width: 8),
      Text(
        'Ashcrest Roofings',
        style: type(
          18,
          color: inverse ? Colors.white : ink,
          weight: FontWeight.w700,
        ),
      ),
    ],
  );
  Widget action(int i, String name, IconData icon) => Expanded(
    child: InkWell(
      onTap: () async {
        if (i != 5) {
          navigate(i);
          return;
        }
        final d = await showDatePicker(
          context: context,
          firstDate: DateTime(2000),
          lastDate: DateTime(2200),
          initialDate: day,
        );
        if (mounted && d != null) {
          navigate(0);
          pickDate(d);
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: i == tab ? look.soft : Colors.transparent,
                borderRadius: BorderRadius.circular(25),
              ),
              child: Icon(icon, color: i == tab ? look.main : muted, size: 22),
            ),
            const SizedBox(height: 4),
            Text(
              name,
              style: type(
                12,
                color: i == tab ? look.main : muted,
                weight: i == tab ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    ),
  );
  Widget bottom() => Material(
    elevation: 8,
    shadowColor: look.deep.withValues(alpha:.24),
    color: Colors.white,
    child: SafeArea(
      top: false,
      child: Row(
        children: [
          for (final d
              in pages
                  .where((v) => v.$1 != 3 || cloud?.quotes != false)
                  .take(2))
            action(d.$1, d.$2, d.$3),
          if (widget.team?.can('create') ?? true)
            IconButton.filled(
              tooltip: 'New enquiry',
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xffd95610),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                fixedSize: const Size(50, 50),
              ),
              onPressed: ready ? () => edit() : null,
              icon: const Icon(Icons.add, size: 26),
            ),
          if (cloud?.quotes == false)
            action(5, 'Calendar', Icons.calendar_month_outlined),
          for (final d
              in pages
                  .where((v) => v.$1 != 3 || cloud?.quotes != false)
                  .skip(2))
            action(d.$1, d.$2, d.$3),
        ],
      ),
    ),
  );
  Widget side() => SizedBox(
    width: 216,
    child: Material(
      color: look.deep,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 14, bottom: 36),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: brand(inverse: true),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 0, 10),
            child: Text(
              'WORKSPACE',
              style: type(
                11,
                color: Colors.white70,
              ).copyWith(letterSpacing: 1.6),
            ),
          ),
          for (final d in pages.where(
            (v) => v.$1 != 3 || cloud?.quotes != false,
          ))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                selected: d.$1 == tab,
                selectedTileColor: Colors.white,
                selectedColor: look.deep,
                textColor: Colors.white,
                iconColor: Colors.white,
                leading: Icon(d.$3, size: 21),
                title: Text(d.$2),
                onTap: () => navigate(d.$1),
              ),
            ),
          const Divider(color: Colors.white24, height: 48),
          ListTile(
            leading: const Icon(Icons.settings_outlined, color: Colors.white),
            title: const Text(
              'Settings',
              style: TextStyle(color: Colors.white),
            ),
            subtitle: Text(look.label, style: type(12, color: Colors.white70)),
            onTap: settings,
          ),
        ],
      ),
    ),
  );
  Widget bar(bool wide, DateTime now) {
    final n = pendingFor(tasks, now).length;
    return Row(
      children: [
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: wide
                ? Text(
                    'Sales workspace',
                    style: type(17, weight: FontWeight.w600),
                  )
                : brand(),
          ),
        ),
        if (widget.team != null)
          IconButton(
            tooltip: widget.team!.admin
                ? 'Company dashboard'
                : 'Sales dashboard',
            onPressed: accounts,
            icon: const Icon(Icons.bar_chart_rounded),
          ),
        if (!wide)
          IconButton(
            tooltip: 'Settings',
            onPressed: settings,
            icon: const Icon(Icons.settings_outlined, size: 22),
          ),
        IconButton(
          tooltip: 'Reminders',
          onPressed: () => showPending(manual: true),
          icon: Badge(
            isLabelVisible: n > 0,
            label: Text('$n'),
            backgroundColor: red,
            child: const Icon(Icons.notifications_none_rounded, size: 25),
          ),
        ),
        if (wide && (widget.team?.can('create') ?? true)) ...[
          const SizedBox(width: 18),
          FilledButton.icon(
            onPressed: ready ? () => edit() : null,
            icon: const Icon(Icons.add, size: 19),
            label: const Text('New enquiry'),
          ),
        ],
      ],
    );
  }

  Widget overview(DateTime now, bool wide) {
    final open = dated.where((t) => t.open).length;
    final follow = pendingFor(dated, now).length;
    final quotes = dated.where((t) => t.stage == Activity.quoted).length;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: panel(color: look.deep, radius: 19),
      child: Stack(
        children: [
          Positioned.fill(
            child: Align(
              alignment: Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: wide ? 0.56 : .65,
                heightFactor: 1,
                child: Image.asset(
                  'assets/kerala.png',
                  fit: BoxFit.cover,
                  alignment: const Alignment(.95, .38),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    look.deep,
                    look.deep,
                    look.deep.withValues(alpha: .84),
                    look.deep.withValues(alpha: .05),
                  ],
                  stops: [0, wide ? 0.44 : .35, wide ? 0.59 : .55, 1],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(wide ? 26 : 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${week[now.weekday - 1]}  ·  ${brief(now)}',
                  style: type(13, color: Colors.white),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: wide ? 44 : 22,
                  runSpacing: 8,
                  children: [
                    for (final m in [
                      (open, 'Open leads'),
                      (follow, 'Follow-ups'),
                      if (wide && cloud?.quotes != false)
                        (quotes, 'Quotes sent'),
                    ])
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${m.$1}',
                            style: type(
                              wide ? 30 : 26,
                              color: Colors.white,
                              weight: FontWeight.w600,
                            ),
                          ),
                          Text(m.$2, style: type(13, color: Colors.white)),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget filters() => Wrap(
    spacing: 7,
    runSpacing: 6,
    children: [
      for (final h in <Heat?>[null, ...Heat.values])
        Semantics(
          selected: filter == h,
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => choose(h),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
              decoration: panel(
                color: filter == h ? look.main : Colors.white,
                radius: 20,
                border: filter == h ? look.main : line,
              ),
              child: Text(
                '${h?.label ?? "All"} ${dated.where((t) => h == null || t.heat == h).length}',
                style: type(13, color: filter == h ? Colors.white : muted),
              ),
            ),
          ),
        ),
    ],
  );
  Widget search() => TextField(
    controller: query,
    onChanged: (_) => redraw(),
    decoration: InputDecoration(
      hintText: 'Search name, phone or location',
      prefixIcon: const Icon(Icons.search, size: 22),
      suffixIcon: query.text.isEmpty
          ? cloud?.voice == false ? null : Mic(
              team: cloud,
              onText: (v) {
                query.text = v;
                redraw();
              },
            )
          : IconButton(
              tooltip: 'Clear',
              onPressed: () {
                query.clear();
                redraw();
              },
              icon: const Icon(Icons.close),
            ),
    ),
  );

  Widget dateStrip() => Column(
    children: [
      Row(
        children: [
          Expanded(
            child: TextButton.icon(
              style: TextButton.styleFrom(alignment: Alignment.centerLeft),
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(
                '${week[day.weekday - 1]}, ${brief(day)} ${day.year}',
                style: type(16),
              ),
              onPressed: () async {
                final chosen = await showDatePicker(
                  context: context,
                  initialDate: day,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2200),
                );
                if (chosen != null && mounted) {
                  pickDate(chosen);
                }
              },
            ),
          ),
          IconButton(
            tooltip: 'Jump to today',
            onPressed: () => navigate(0),
            icon: const Icon(Icons.today),
          ),
        ],
      ),
      Row(
        children: [
          for (final d in List.generate(
            5,
            (i) => DateTime(day.year, day.month, day.day + i - 2),
          ))
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Material(
                  color: d == day ? look.main : Colors.white,
                  borderRadius: BorderRadius.circular(13),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => pickDate(d),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Column(
                        children: [
                          Text(
                            week[d.weekday - 1].substring(0, 3),
                            style: type(
                              12,
                              color: d == day ? Colors.white : muted,
                            ),
                          ),
                          Text(
                            '${d.day}',
                            style: type(
                              17,
                              color: d == day ? Colors.white : ink,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ],
  );
  Widget person(Task t) {
    final c = [
      look.main,
      const Color(0xff36568a),
      const Color(0xff924d33),
      const Color(0xff66489c),
    ][(t.id - 1) % 4];
    final initials = t.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((x) => x.isNotEmpty)
        .take(2)
        .map((x) => x.characters.first)
        .join()
        .toUpperCase();
    return Row(
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: Color.lerp(Colors.white, c, .11),
          child: Text(
            initials,
            style: type(14, color: c, weight: FontWeight.w600),
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: type(16, weight: FontWeight.w600),
              ),
              if (t.category != null)
                Text(
                  t.categoryLabel,
                  style: type(12, color: look.main),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              const SizedBox(height: 2),
              Text(
                t.location.isNotEmpty
                    ? t.location
                    : t.phone.isEmpty
                    ? 'Enquiry #${t.id}'
                    : t.phone,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: type(13, color: muted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget layoutPicker(bool cards, ValueChanged<bool> chooseLayout) => Container(
    decoration: panel(color:look.soft,radius:14),
    child:Row(mainAxisSize:MainAxisSize.min, children:[
      for(final v in [false,true])
        IconButton(
          tooltip: v ? 'Card view' : 'List view',
          onPressed:()=>chooseLayout(v),
          isSelected: cards==v,
          style: IconButton.styleFrom(backgroundColor:cards==v ? look.main : Colors.transparent,
            foregroundColor:cards==v ? Colors.white : look.deep,
            shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(11))),
          icon:Icon(v ? Icons.grid_view_rounded : Icons.view_list_rounded,size:21)),
    ]),
  );
  Widget control(Task t) {
    if (tab == 3 && widget.team?.can('edit') == false) {
      return const SizedBox.shrink();
    }
    final visit = t.stage == Activity.visit;
    return Row(mainAxisSize: MainAxisSize.min,children:[
      if(tab==1 && (cloud?.leadChat ?? true))
        IconButton(tooltip:'WhatsApp',onPressed:()=>openLeadChat(context,t),
          icon:Container(decoration:panel(color:const Color(0xffe2f7ec),radius:12),
            padding:const EdgeInsets.all(9),
            child:const Icon(Icons.chat_outlined,color:Color(0xff087946),size:19))),
      IconButton(
      tooltip: tab == 3
          ? 'Open quotation'
          : visit
          ? 'Directions'
          : 'Call',
      onPressed: () => tab == 3 ? edit(t) : contact(context, t, map: visit),
      icon: Container(
        decoration: panel(color: look.soft, radius: 12),
        padding: const EdgeInsets.all(9),
        child: Icon(
          tab == 3
              ? Icons.description_outlined
              : visit
              ? Icons.near_me_outlined
              : Icons.call_outlined,
          color: look.main,
          size: 19,
        ),
      ),
    )]);
  }

  Widget stage(Task t) => Text(
    t.stage.label,
    style: type(
      13,
      color: t.stage == Activity.done || t.stage == Activity.confirmed
          ? const Color(0xff167153)
          : muted,
    ),
  );
  Widget timing(Task t, DateTime now) {
    if (tab == 3 && t.area > 0) {
      return Text(
        Estimate(t).detailed ? Estimate(t).range : Estimate(t).total,
        style: type(14, color: look.main),
      );
    }
    if (!t.open) {
      return tag('Closed', muted);
    }
    final late = t.due.isBefore(now);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.schedule, size: 14, color: late ? red : muted),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            '${DateUtils.isSameDay(now, t.due) ? "" : "${brief(t.due)} · "}${clockText(t.due)}',
            style: type(12, color: late ? red : muted),
          ),
        ),
      ],
    );
  }

  Widget record(Task t, DateTime now, bool wide) {
    final badge = tag(t.heat?.label ?? 'Unrated', priority(t.heat));
    if(tab==1 && (!wide || cardLayout==true)){
      final cards = cardLayout ?? true;
      return Container(
        margin: EdgeInsets.only(bottom: cards ? 12 : 1),
        decoration: BoxDecoration(color: Colors.white,
          borderRadius:BorderRadius.circular(cards ? 18 : 4),
          border:cards ? Border.all(color:line) : null),
        child:Material(color:Colors.transparent,child:InkWell(
          borderRadius:BorderRadius.circular(16),onTap:()=>edit(t),
          child:Padding(padding:EdgeInsets.all(cards ? 14 : 9),
            child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              Row(children:[Expanded(child:person(t)),control(t)]),
              if(cards) const Divider(height:24) else const SizedBox(height:6),
              Wrap(spacing:10,runSpacing:6,crossAxisAlignment:WrapCrossAlignment.center,children:[
                badge,stage(t),if(!cards) timing(t,now),
              ]),
              if(cards)...[
                const SizedBox(height:10),
                Row(children:[Expanded(child:Text(t.phone.isEmpty ? 'No phone' : t.phone,
                  style:type(13,color:muted),overflow:TextOverflow.ellipsis)),Flexible(child:timing(t,now))]),
              ],
            ]),
          ),
        )),
      );
    }
    return Container(
      margin: EdgeInsets.only(bottom: wide ? 0 : 10),
      decoration: panel(border: line, radius: wide ? 0 : 16),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.white,
        child: InkWell(
          onTap: () => edit(t),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              wide ? 22 : 14,
              wide ? 11 : 10,
              wide ? 18 : 8,
              wide ? 11 : 13,
            ),
            child: wide
                ? Row(
                    children: [
                      Expanded(flex: 4, child: person(t)),
                      Expanded(
                        flex: 2,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: badge,
                        ),
                      ),
                      Expanded(flex: 3, child: stage(t)),
                      Expanded(flex: 3, child: timing(t, now)),
                      control(t),
                    ],
                  )
                : Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: person(t)),
                          if (tab == 1 &&
                              MediaQuery.sizeOf(context).width >= 390)
                            badge,
                          control(t),
                        ],
                      ),
                      if (tab == 1 && MediaQuery.sizeOf(context).width < 390)
                        Align(alignment: Alignment.centerLeft, child: badge),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Row(
                          children: [
                            Expanded(child: stage(t)),
                            const SizedBox(width: 6),
                            Flexible(child: timing(t, now)),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget workspace(List<Task> items, DateTime now, bool wide, int count) {
    final title = ['Follow-ups', 'Leads', '', 'Quotes', 'Works'][tab];
    return Scaffold(
      bottomNavigationBar: wide ? null : bottom(),
      body: SafeArea(
        child: Row(
          children: [
            if (wide) side(),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 1220 : 640),
                  child: CustomScrollView(
                    key: ValueKey(tab),
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          wide ? 32 : 16,
                          wide ? 22 : 8,
                          wide ? 32 : 16,
                          0,
                        ),
                        sliver: SliverList.list(
                          children: [
                            bar(wide, now),
                            SizedBox(height: wide ? 22 : 10),
                            if (tab == 1) ...[
                              overview(now, wide),
                              dateControl(),
                            ],
                            if (tab == 0) dateStrip(),
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '$title · ${items.length}',
                                    style: type(21, weight: FontWeight.w700),
                                  ),
                                ),
                                if(tab==1) layoutPicker(cardLayout ?? !wide,changeLayout),
                                if (tab == 1 && widget.team?.admin == true)
                                  IconButton(
                                    onPressed: bin,
                                    tooltip: 'Deleted records',
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                if (tab == 0 && count > 0)
                                  tag('$count overdue', red),
                                if (tab != 0 && wide)
                                  SizedBox(width: 350, child: search()),
                              ],
                            ),
                            if (tab != 0 && !wide) ...[
                              const SizedBox(height: 12),
                              search(),
                            ],
                            if (tab == 1) ...[
                              const SizedBox(height: 12),
                              filters(),
                            ],
                            const SizedBox(height: 14),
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
                              Container(
                                decoration: panel(border: line),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 32,
                                  horizontal: 16,
                                ),
                                child: Column(
                                  children: [
                                    Icon(
                                      tab == 0
                                          ? Icons.event_available_outlined
                                          : Icons.person_search_outlined,
                                      color: look.main,
                                      size: 32,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      query.text.isNotEmpty ||
                                              filter != null ||
                                              period != null
                                          ? 'No matching records'
                                          : [
                                              "No follow-ups due",
                                              "No leads yet",
                                              "",
                                              "No quotes yet",
                                              "No works yet",
                                            ][tab],
                                      style: type(17, weight: FontWeight.w600),
                                    ),
                                    const SizedBox(height: 8),
                                    if (query.text.isNotEmpty ||
                                        filter != null ||
                                        period != null)
                                      TextButton(
                                        onPressed: () => navigate(tab),
                                        child: const Text('Clear filters'),
                                      )
                                    else if (tab == 4)
                                      Text(
                                        'Confirmed and completed work appears here.',
                                        style: type(14, color: muted),
                                      )
                                    else if (widget.team?.can('create') ?? true)
                                      FilledButton.icon(
                                        onPressed: () => edit(),
                                        icon: const Icon(Icons.add),
                                        label: const Text('New enquiry'),
                                      ),
                                  ],
                                ),
                              ),
                            if (wide && items.isNotEmpty && !(tab==1 && cardLayout==true))
                              Container(
                                padding: const EdgeInsets.fromLTRB(
                                  22,
                                  15,
                                  18,
                                  15,
                                ),
                                decoration: BoxDecoration(
                                  color: look.soft,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(14),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    for (final h in [
                                      (4, 'Client'),
                                      (2, 'Priority'),
                                      (3, 'Stage'),
                                      (
                                        3,
                                        tab == 3
                                            ? 'Installed price'
                                            : 'Next reminder',
                                      ),
                                    ])
                                      Expanded(
                                        flex: h.$1,
                                        child: Text(
                                          h.$2,
                                          style: type(
                                            13,
                                            color: look.deep,
                                            weight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    SizedBox(width: tab==1 && (cloud?.leadChat ?? true) ? 106 : 53),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          wide ? 32 : 16,
                          0,
                          wide ? 32 : 16,
                          20,
                        ),
                        sliver: wide && tab==1 && cardLayout==true
                          ? SliverList.builder(
                              itemCount:(items.length+1)~/2,
                              itemBuilder:(_,i)=>Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
                                Expanded(child:record(items[2*i],now,false)),
                                const SizedBox(width:14),
                                Expanded(child:2*i+1<items.length ? record(items[2*i+1],now,false) : const SizedBox.shrink()),
                              ]))
                          : SliverList.builder(
                          itemCount: items.length,
                          itemBuilder: (_, i) => record(items[i], now, wide),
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
}


Future<void> openLeadChat(BuildContext context,Task t) async {
  final phone=whatsappPhone(t.phone);
  if(phone!=null){
    try {
      if(await launchUrl(Uri.https('wa.me','/$phone'),mode:LaunchMode.externalApplication)) return;
    } catch (_) {}
  }
  if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content:Text(phone==null ? 'Check the phone number and country code.' : 'Could not open WhatsApp.')));
}
