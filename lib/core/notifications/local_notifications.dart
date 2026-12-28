import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

class LocalNotifications {
  LocalNotifications._();
  static const scheduledMessage = 'Reminder scheduled.';
  static const approximateMessage =
      'Reminder scheduled. Allow precise timing to avoid delays.';
  static Future<bool> requestPreciseTiming() async {
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.requestExactAlarmsPermission() == true;
    } catch (_) {
      return false;
    }
  }

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static Future<void> _queue = Future.value();

  static Future<void> init() async {
    if (_ready) return;
    try {
      const apple = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      _ready =
          await _plugin.initialize(
            settings: const InitializationSettings(
              android: AndroidInitializationSettings('ic_follow_up'),
              iOS: apple,
              macOS: apple,
            ),
          ) ==
          true;
    } catch (e) {
      debugPrint('Reminder initialization failed: ${e.runtimeType}');
    }
  }

  static DateTime? when(String? date, String? time) {
    final d = DateTime.tryParse(date ?? '');
    final parts = (time ?? '09:00').split(':');
    if (d == null || parts.length != 2) return null;
    final h = int.tryParse(parts.first), m = int.tryParse(parts.last);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return DateTime(d.year, d.month, d.day, h, m);
  }

  // Use a reproducible Android integer ID across app restarts.
  static int idFor(String key) {
    int hash = 0x811c9dc5;
    for (final unit in key.codeUnits) {
      hash = ((hash ^ unit) * 16777619) & 0x7fffffff;
    }
    return hash;
  }

  static Future<String?> syncNote(
    String id,
    Map<String, dynamic>? note, {
    bool interactive = false,
  }) {
    final task = _queue.then((_) => _apply(id, note, interactive));
    _queue = task.then((_) {});
    return task;
  }

  static Future<String?> _apply(
    String key,
    Map<String, dynamic>? note,
    bool interactive,
  ) async {
    try {
      await init();
      if (!_ready) return 'Reminder unavailable on this device.';
      final id = idFor('note/$key');
      final scheduled = when(note?['follow'], note?['followTime']);
      final enabled = note?['notify'] == true && note?['archived'] != true;
      if (!enabled || scheduled == null || !scheduled.isAfter(DateTime.now())) {
        await _plugin.cancel(id: id);
        return enabled ? 'Choose a future follow-up time.' : null;
      }
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      bool exact = true;
      if (android != null) {
        final allowed = interactive
            ? await android.requestNotificationsPermission()
            : await android.areNotificationsEnabled();
        if (allowed != true) {
          await _plugin.cancel(id: id);
          return 'Note saved. Allow notifications in Android settings for reminders.';
        }
        exact = await android.canScheduleExactNotifications() == true;
      } else if (interactive && defaultTargetPlatform == TargetPlatform.iOS) {
        final allowed = await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true);
        if (allowed != true) {
          return 'Note saved. Enable notifications in Settings for reminders.';
        }
      }
      await _plugin.zonedSchedule(
        id: id,
        title: 'Follow-up reminder',
        body: 'Open Billoraft by Mikhael Events to review your private note.',
        payload: 'note/$key',
        scheduledDate: tz.TZDateTime.from(scheduled, tz.UTC),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'note_follow_ups',
            'Note follow-ups',
            channelDescription: 'Reminders for scheduled private notes',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
      return exact ? scheduledMessage : approximateMessage;
    } catch (e) {
      debugPrint('Reminder update failed: ${e.runtimeType}');
      return 'Note saved. Check notification settings and retry the reminder.';
    }
  }

  static void clear() {
    _queue = _queue.then((_) async {
      try {
        await init();
        if (_ready) await _plugin.cancelAll();
      } catch (e) {
        debugPrint('Reminder cleanup failed: ${e.runtimeType}');
      }
    });
  }
}
