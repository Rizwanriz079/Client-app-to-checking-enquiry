import 'dart:typed_data';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'tasks.dart';

enum AlertTone {
  chime('Classic', 'Three-second chime'),
  soft('Light', 'One gentle bell'),
  pulse('Pulse', 'Three quick alerts');
  const AlertTone(this.label,this.hint);
  final String label, hint;
  String get resource => 'ashcrest_$name';
  String get channel => 'ashcrest_followups_v5_$name';
}
class Reminders {
  final plugin = FlutterLocalNotificationsPlugin();
  static NotificationDetails details(AlertTone tone,[bool follow = false]) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          tone.channel,
          'Customer follow-ups · ${tone.label}',
          importance: Importance.high,
          priority: Priority.high,
          sound: RawResourceAndroidNotificationSound(tone.resource),
          playSound: true,
          enableVibration: true,
          vibrationPattern: Int64List.fromList([0, 280, 180, 280, 180, 350]),
          actions: follow
              ? const [
                  AndroidNotificationAction(
                    'call',
                    'Call now',
                    showsUserInterface: true,
                  ),
                  AndroidNotificationAction(
                    'later',
                    'Remind in 4 hours',
                    showsUserInterface: true,
                  ),
                  AndroidNotificationAction(
                    'done',
                    'Followed up',
                    showsUserInterface: true,
                  ),
                ]
              : null,
          visibility: NotificationVisibility.private,
        ),
        iOS: DarwinNotificationDetails(
          categoryIdentifier: follow ? 'follow' : null,
          sound: 'ridge_double.wav',
          presentSound: true,
          presentAlert: true,
        ),
      );
  Future<String?> start(void Function(String?) tap) async {
    await plugin.initialize(
      settings: InitializationSettings(
        android: AndroidInitializationSettings('ic_ridge'),
        iOS: DarwinInitializationSettings(
          notificationCategories: [
            DarwinNotificationCategory(
              'follow',
              actions: [
                for (final a in [
                  ('call', 'Call now'),
                  ('later', 'Remind in 4 hours'),
                  ('done', 'Followed up'),
                ])
                  DarwinNotificationAction.plain(
                    a.$1,
                    a.$2,
                    options: {DarwinNotificationActionOption.foreground},
                  ),
              ],
            ),
          ],
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) =>
          tap('${r.payload}|${r.actionId ?? ''}'),
    );
    final android = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    for(final tone in AlertTone.values) {
    await android?.createNotificationChannel(AndroidNotificationChannel(
      tone.channel, 'Customer follow-ups · ${tone.label}',
      importance: Importance.high, enableVibration: true,
      sound: RawResourceAndroidNotificationSound(tone.resource),
    ));
    }
    final r =
        (await plugin.getNotificationAppLaunchDetails())?.notificationResponse;
    return r == null ? null : '${r.payload}|${r.actionId ?? ""}';
  }

  Future<bool> enabled({bool ask = false}) async {
    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return (await (ask
              ? android.requestNotificationsPermission()
              : android.areNotificationsEnabled())) ??
          false;
    }
    final ios = plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ask) {
      await ios?.requestPermissions(alert: true, sound: true, badge: true);
    }
    return (await ios?.checkPermissions())?.isEnabled ?? false;
  }

  Future<void> test(AlertTone tone) => plugin.show(
    id: 1,
    title: 'Ashcrest Roofings · Sound test',
    body: tone.label,
    notificationDetails: details(tone),
  );
  Future<Set<int>> sync(List<Task> tasks, {int hour = 18, int minute = 0,required AlertTone tone}) async {
    final alerts = schedule(tasks, DateTime.now(), hour: hour, minute: minute);
    final wanted = {
      for (final a in alerts)
        a.id:
            '${a.task.id}|${a.task.due.millisecondsSinceEpoch}|${a.task.stage.name}|${a.time.millisecondsSinceEpoch}|${a.task.name}|${tone.channel}|${a.task.site}',
    };
    final pending = await plugin.pendingNotificationRequests();
    final unchanged = <int>{};
    for (final p in pending) {
      if (wanted.containsKey(p.id) && wanted[p.id] == p.payload) {
        unchanged.add(p.id);
      } else {
        await plugin.cancel(id: p.id);
      }
    }
    for (final a in alerts) {
      if (unchanged.contains(a.id) || !a.time.isAfter(DateTime.now())) continue;
      await plugin.zonedSchedule(
        id: a.id,
        title: '${a.task.stage.action} · ${a.task.name}',
        body: a.id % 100 == 99
            ? 'Still pending · ${a.task.site} · Update follow-up'
            : '${a.task.site} · Tap to update or snooze',
        scheduledDate: tz.TZDateTime.from(a.time, tz.UTC),
        notificationDetails: details(tone,true),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: wanted[a.id],
      );
    }
    return alerts.map((a)=>a.task.id).toSet();
  }
}


