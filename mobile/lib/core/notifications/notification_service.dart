import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'reminder_times.dart';

class PlannedReminder {
  const PlannedReminder({required this.id, required this.when, required this.title, required this.body, required this.payload});

  final int id;
  final DateTime when;
  final String title;
  final String body;
  final String payload;
}

class NotificationService {
  NotificationService._();

  static final instance = NotificationService._();
  final _plugin = FlutterLocalNotificationsPlugin();
  var _ready = false;
  void Function(String payload)? onOpen;

  Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      final local = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(local));
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const ios = DarwinInitializationSettings();
      await _plugin.initialize(
        const InitializationSettings(android: android, iOS: ios),
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload != null && payload.isNotEmpty) onOpen?.call(payload);
        },
      );
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          );
      _ready = true;
    } catch (error, stack) {
      debugPrint('Bildirimler başlatılamadı: $error\n$stack');
    }
  }

  Future<void> cancelAll() async {
    if (!_ready) return;
    await _plugin.cancelAll();
  }

  Future<void> apply({
    required StreakReminderPlan streakPlan,
    required List<PlannedReminder> fixed,
  }) async {
    if (!_ready) return;
    await _plugin.cancelAll();
    final now = tz.TZDateTime.now(tz.local);
    final streakWhen = switch (streakPlan) {
      StreakReminderPlan.none => null,
      StreakReminderPlan.today => _at(now, streakHour),
      StreakReminderPlan.tomorrow => _at(now.add(const Duration(days: 1)), streakHour),
    };
    if (streakWhen != null && streakWhen.isAfter(now)) {
      await _once(streakNotificationId, streakWhen, 'Serin kaçıyor 🔥', 'Serini kaybetmemek için bugün bir işlem gir.', 'streak');
    }
    final nextMonth = _nextMonthStart(now);
    await _plugin.zonedSchedule(
      monthlyReportNotificationId,
      'Aylık raporun hazır 📊',
      'Geçen ayın özeti Raporlar sayfasında seni bekliyor.',
      nextMonth,
      _details(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.dayOfMonthAndTime,
      payload: 'reports',
    );
    for (final item in fixed.take(fixedNotificationWindow)) {
      final when = tz.TZDateTime.from(item.when, tz.local);
      if (!when.isAfter(now)) continue;
      await _once(item.id, when, item.title, item.body, item.payload);
    }
  }

  Future<void> _once(int id, tz.TZDateTime when, String title, String body, String payload) {
    return _plugin.zonedSchedule(
      id,
      title,
      body,
      when,
      _details(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload,
    );
  }

  NotificationDetails _details() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        'reminders',
        'Hatırlatmalar',
        channelDescription: 'Seri, rapor ve düzenli işlem hatırlatmaları',
        importance: Importance.defaultImportance,
      ),
      iOS: DarwinNotificationDetails(),
    );
  }

  tz.TZDateTime _at(tz.TZDateTime day, int hour) {
    return tz.TZDateTime(tz.local, day.year, day.month, day.day, hour);
  }

  tz.TZDateTime _nextMonthStart(tz.TZDateTime now) {
    final thisMonth = tz.TZDateTime(tz.local, now.year, now.month, 1, monthlyReportHour);
    if (thisMonth.isAfter(now)) return thisMonth;
    final next = DateTime(now.year, now.month + 1, 1);
    return tz.TZDateTime(tz.local, next.year, next.month, 1, monthlyReportHour);
  }
}
