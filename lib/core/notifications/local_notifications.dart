import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class LocalNotifications {
  LocalNotifications._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static bool _tzReady = false;

  static Future<void> init() async {
    if (_ready) return;
    _ensureTz();
    try {
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwin = DarwinInitializationSettings();
      const settings = InitializationSettings(
        android: android,
        iOS: darwin,
        macOS: darwin,
      );
      await _plugin.initialize(settings: settings);
      _ready = true;
    } catch (e) {
      debugPrint('LocalNotifications init skipped: $e');
    }
  }

  static void _ensureTz() {
    if (_tzReady) return;
    tzdata.initializeTimeZones();
    _tzReady = true;
  }

  static int idFor(String key) => key.hashCode & 0x7fffffff;

  static Future<void> syncNote({
    required String noteId,
    required String text,
    required bool enabled,
    required bool archived,
    String? followDate,
    String? followTime,
  }) async {
    await init();
    if (!_ready) return;
    final id = idFor('note/$noteId');
    if (!enabled || archived || followDate == null || followDate.isEmpty) {
      try {
        await _plugin.cancel(id: id);
      } catch (_) {}
      return;
    }

    final d = DateTime.tryParse(followDate);
    if (d == null) return;
    final parts = (followTime ?? '09:00').split(':');
    final hour = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 9;
    final minute = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
    final scheduled = DateTime(d.year, d.month, d.day, hour, minute);
    if (!scheduled.isAfter(DateTime.now())) {
      try {
        await _plugin.cancel(id: id);
      } catch (_) {}
      return;
    }

    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true);
      }

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'note_follow_ups',
          'Note follow-ups',
          channelDescription: 'Reminders for scheduled private notes',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      );

      await _plugin.zonedSchedule(
        id: id,
        title: 'Follow-up reminder',
        body: text,
        scheduledDate: tz.TZDateTime.from(scheduled, tz.UTC),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (e) {
      debugPrint('LocalNotifications schedule skipped: $e');
    }
  }
}
