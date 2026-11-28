import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Optional, gentle daily reminder. Disabled by default.
class NotificationService {
  static const int _reminderId = 1001;
  static const String _channelId = 'daily_reminder';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    try {
      tzdata.initializeTimeZones();
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(info.identifier));
      } catch (_) {
        // Falls back to UTC offsets if the zone name is unknown.
      }
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
        ),
      );
      _initialized = true;
    } catch (e) {
      debugPrint('Bildirishnomalarni ishga tushirib bo\'lmadi: $e');
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  /// Asks for the Android 13+ notification permission. Returns true if
  /// notifications may be shown.
  Future<bool> requestPermission() async {
    await init();
    final android = _android;
    if (android == null) return false;
    final granted = await android.requestNotificationsPermission();
    return granted ?? await android.areNotificationsEnabled() ?? false;
  }

  /// Schedules a daily reminder at [minutesOfDay] local time.
  Future<void> scheduleDaily(int minutesOfDay) async {
    await init();
    if (!_initialized) return;
    await _plugin.cancel(id: _reminderId);
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(tz.local, now.year, now.month, now.day,
        minutesOfDay ~/ 60, minutesOfDay % 60);
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    await _plugin.zonedSchedule(
      id: _reminderId,
      title: 'Istig\'for',
      body: 'Bugun ham bir oz vaqt ajratishingiz mumkin.',
      scheduledDate: at,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Kunlik eslatma',
          channelDescription: 'Ixtiyoriy, yumshoq kunlik eslatma',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      ),
      // Inexact scheduling needs no special alarm permission.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancelReminder() async {
    await init();
    if (!_initialized) return;
    await _plugin.cancel(id: _reminderId);
  }
}
