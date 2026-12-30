import 'dart:typed_data';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'tasks.dart';

class Reminders {
  final plugin = FlutterLocalNotificationsPlugin();
  static NotificationDetails details([bool follow = false]) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          'ashcrest_followups_v4',
          'Customer follow-ups',
          importance: Importance.high,
          priority: Priority.high,
          sound: RawResourceAndroidNotificationSound('ashcrest_chime'),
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
    await android?.createNotificationChannel(const AndroidNotificationChannel(
      'ashcrest_followups_v4', 'Customer follow-ups',
      importance: Importance.high, enableVibration: true,
      sound: RawResourceAndroidNotificationSound('ashcrest_chime'),
    ));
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

  Future<void> test() => plugin.show(
    id: 1,
    title: 'Ashcrest Roofings · Sound test',
    body: 'Follow-up alert',
    notificationDetails: details(),
  );
  Future<Set<int>> sync(List<Task> tasks, {int hour = 18, int minute = 0}) async {
    final alerts = schedule(tasks, DateTime.now(), hour: hour, minute: minute);
    final wanted = {
      for (final a in alerts)
        a.id:
            '${a.task.id}|${a.task.due.millisecondsSinceEpoch}|${a.task.stage.name}|${a.time.millisecondsSinceEpoch}|${a.task.name}|alert-v4|${a.task.site}',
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
        notificationDetails: details(true),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: wanted[a.id],
      );
    }
    return alerts.map((a)=>a.task.id).toSet();
  }
}

