part of 'main.dart';

extension _Leads on _AgendaState {
  Widget filters() => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Wrap(
      spacing: 6,
      children: [
        for (final h in <Heat?>[null, ...Heat.values])
          ChoiceChip(
            showCheckmark: false,
            selected: filter == h,
            label: Text(
              '${h?.label ?? "All"} ${tasks.where((t) => h == null || t.heat == h).length}',
            ),
            selectedColor: teal,
            labelStyle: TextStyle(
              color: filter == h ? Colors.white : teal,
              fontWeight: FontWeight.bold,
            ),
            onSelected: (_) => choose(h),
          ),
      ],
    ),
  );

  Widget desktopNav() => SizedBox(
    width: 228,
    child: Material(
      color: const Color(0xffedf7f5),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 18),
          const Row(
            children: [
              Icon(Icons.roofing, color: teal, size: 34),
              SizedBox(width: 8),
              Text('Ridge', style: heading),
            ],
          ),
          const SizedBox(height: 32),
          FilledButton.icon(
            onPressed: ready ? () => edit() : null,
            icon: const Icon(Icons.add),
            label: const Text('New enquiry'),
          ),
          const SizedBox(height: 24),
          for (final d in [
            (1, 'Leads', Icons.people_outline),
            (0, 'Today', Icons.calendar_today_outlined),
            (3, 'Quotes', Icons.description_outlined),
            (4, 'Jobs', Icons.engineering_outlined),
          ])
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              selected: tab == d.$1,
              selectedTileColor: Colors.white,
              leading: Icon(d.$3),
              title: Text(d.$2),
              onTap: () => navigate(d.$1),
            ),
        ],
      ),
    ),
  );

  Future<void> showPending({bool eveningCheck = false}) async {
    if (!mounted ||
        !ready ||
        showing ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final now = DateTime.now();
    final list = pendingFor(tasks, now, eveningOnly: eveningCheck);
    if (list.isEmpty) return;
    showing = true;
    if (!now.isBefore(evening(now))) checkedEvening = DateUtils.dateOnly(now);
    navigate(1);
    final selected = await showDialog<Task>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          '${eveningCheck ? "Still pending" : "Today & overdue"} · ${list.length}',
        ),
        contentPadding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final t in list)
                  ListTile(
                    leading: Icon(
                      Icons.schedule,
                      color: t.due.isBefore(now) ? Colors.red : teal,
                    ),
                    title: Text(
                      t.name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${t.stage.action} · ${t.heat?.label ?? "Unrated"}\n${stamp(t.due)}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pop(ctx, t),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('View all leads'),
          ),
        ],
      ),
    );
    showing = false;
    if (selected != null && mounted) await edit(selected);
  }

  void checkTime() {
    final now = DateTime.now();
    if (!ready ||
        !mounted ||
        showing ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (!DateUtils.isSameDay(lastCheck, now)) {
      lastCheck = now;
      showPending();
      return;
    }
    final time = lastCheck;
    lastCheck = now;
    if (!now.isBefore(evening(now)) &&
        !DateUtils.isSameDay(checkedEvening, now)) {
      if (pendingFor(tasks, now, eveningOnly: true).isNotEmpty) {
        showPending(eveningCheck: true);
        return;
      }
    }
    if (kIsWeb &&
        tasks.any(
          (t) => t.open && t.due.isAfter(time) && !t.due.isAfter(now),
        )) {
      showPending();
    }
  }
}
