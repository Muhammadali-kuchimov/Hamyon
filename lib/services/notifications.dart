import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/models.dart';

/// Vazifa va tadbir eslatmalari — internetsiz, telefonning o'zida ishlaydi.
class Notifier {
  Notifier._();
  static final instance = Notifier._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      'Eslatmalar',
      channelDescription: 'Vazifa va tadbir eslatmalari',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
  );

  Future<void> init() async {
    try {
      tzdata.initializeTimeZones();
      try {
        tz.setLocalLocation(tz.getLocation('Asia/Tashkent'));
      } catch (_) {}
      await _plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ));
      _ready = true;
    } catch (e) {
      debugPrint('Notifier init: $e');
    }
  }

  Future<void> requestPermission() async {
    if (!_ready) return;
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  int _nid(String id) => id.hashCode & 0x7fffffff;

  Future<void> cancel(String id) async {
    if (!_ready) return;
    await _plugin.cancel(_nid(id));
  }

  Future<void> _schedule(String id, String title, String body, DateTime at, {DateTimeComponents? repeat}) async {
    if (!_ready) return;
    await cancel(id);
    if (repeat == null && !at.isAfter(DateTime.now())) return;
    try {
      await _plugin.zonedSchedule(
        _nid(id),
        title,
        body,
        tz.TZDateTime.from(at, tz.local),
        _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: repeat,
      );
    } catch (e) {
      debugPrint('schedule: $e');
    }
  }

  Future<void> syncTask(TaskItem t) async {
    if (t.done || !t.remind || t.dueAt == null) return cancel(t.id);
    await _schedule(t.id, '⏰ ${t.title}', 'Vaqti keldi', t.due!);
  }

  Future<void> syncEvent(CalEvent e) async {
    if (!e.remind) return cancel(e.id);
    final d = e.dateTime;
    final emoji = e.type == EventKind.birthday ? '🎂' : (e.type == EventKind.meeting ? '🤝' : '📅');
    final body = e.type == EventKind.birthday ? "Bugun tug'ilgan kun — tabriklashni unutmang" : 'Bugun';
    if (e.yearly) {
      final now = DateTime.now();
      var next = DateTime(now.year, d.month, d.day, 9);
      if (!next.isAfter(now)) next = DateTime(now.year + 1, d.month, d.day, 9);
      await _schedule(e.id, '$emoji ${e.title}', body, next, repeat: DateTimeComponents.dateAndTime);
    } else {
      // Vaqti ko'rsatilmagan bo'lsa — ertalab 9:00 da
      final at = (d.hour == 0 && d.minute == 0) ? DateTime(d.year, d.month, d.day, 9) : d;
      await _schedule(e.id, '$emoji ${e.title}', body, at);
    }
  }

  Future<void> syncDebt(Debt d) async {
    if (d.dueDate == null || d.closed) return cancel(d.id);
    final due = DateTime.fromMillisecondsSinceEpoch(d.dueDate!);
    final who = d.direction == DebtDirection.gave ? '${d.person} sizga qaytarishi kerak' : '${d.person}ga qaytarishingiz kerak';
    await _schedule(d.id, '🤝 Qarz muddati', who, DateTime(due.year, due.month, due.day, 10));
  }
}
