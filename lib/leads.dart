part of 'main.dart';

extension _Leads on _AgendaState {
  Future<void> showPending({
    bool eveningCheck = false,
    bool automatic = false,
    bool manual = false,
  }) async {
    if (!mounted ||
        !ready ||
        showing ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final now = DateTime.now();
    final list = pendingFor(
      tasks,
      now,
      eveningOnly: eveningCheck,
      hour: rules.hour, minute: rules.minute,
    );
    if (list.isEmpty && !manual) return;
    if (!manual && rules.values['popup'] != true) return;
    final dayKey = DateUtils.dateOnly(now).toIso8601String();
    if (automatic && lastPopup == dayKey) return;
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final next =
        tasks
            .where(
              (t) =>
                  rules.values['tomorrow'] == true &&
                  t.open &&
                  DateUtils.isSameDay(t.due, tomorrow),
            )
            .toList()
          ..sort((a, b) => a.due.compareTo(b.due));
    final finished = tasks
        .where((t) => DateUtils.isSameDay(t.followed, now))
        .toList();
    lastPopup = dayKey;
    if (widget.preview == null) {
      unawaited(store.setString('lastPopup', dayKey).catchError((_) {}));
    }

    showing = true;
    if (!now.isBefore(evening(now, rules.hour, rules.minute))) {
      checkedEvening = DateUtils.dateOnly(now);
    }
    if (automatic) navigate(1);
    final selected = await showDialog<Task>(
      context: context,
      builder: (ctx) =>
          reminderDialog(ctx, list, now, eveningCheck, next, finished),
    );
    showing = false;
    if (selected != null && mounted) {
      navigate(1);
      await edit(selected);
    }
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
      showPending(automatic: true);
      return;
    }
    final time = lastCheck;
    lastCheck = now;
    if (rules.hour > 0 &&
        !now.isBefore(evening(now, rules.hour, rules.minute)) &&
        !DateUtils.isSameDay(checkedEvening, now)) {
      if (pendingFor(
        tasks,
        now,
        eveningOnly: true,
        hour: rules.hour, minute: rules.minute,
      ).isNotEmpty) {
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

