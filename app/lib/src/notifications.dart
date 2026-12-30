import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';

/// Seconds (on the server clock) until the earliest thing on the farm becomes ready, or
/// null when nothing is still growing. Already-ripe plots and ready animals are ignored:
/// the player can see them, and a reminder for them would fire immediately.
int? secondsUntilNextReady(Farm farm, int serverNow) {
  int? soonest;
  void consider(int? readyAt) {
    if (readyAt == null || readyAt <= serverNow) return;
    if (soonest == null || readyAt < soonest!) soonest = readyAt;
  }

  for (final p in farm.plots) {
    if (p.cropId != null) consider(p.readyAt);
  }
  for (final a in farm.animals) {
    consider(a.readyAt);
  }
  return soonest == null ? null : soonest! - serverNow;
}

abstract class NotificationScheduler {
  Future<void> cancel();
  Future<void> scheduleIn(Duration delay, {required String title, required String body});
}

/// Keeps exactly one pending "something is ready" reminder, for the earliest ready time.
/// It is re-evaluated whenever the farm changes, so it always matches the server state.
class ReadyReminder {
  final NotificationScheduler scheduler;
  ReadyReminder(this.scheduler);

  Future<void> _last = Future.value();

  /// One call at a time: a cancel that overtakes a schedule would leave two reminders or none.
  /// Reminders are best effort, so a failure never breaks the game.
  Future<void> _queue(Future<void> Function() action) => _last = _last.then((_) => action()).catchError((Object e) {
        debugPrint('Reminder update failed: $e');
      });

  Future<void> update(Farm farm, int serverNow) {
    final seconds = secondsUntilNextReady(farm, serverNow);
    return _queue(() async {
      await scheduler.cancel();
      if (seconds == null) return;
      await scheduler.scheduleIn(
        Duration(seconds: seconds),
        title: 'Ферма 2007',
        body: 'Что-то созрело! Заходи на ферму 🌾',
      );
    });
  }

  /// The player has left the account.
  Future<void> cancel() => _queue(scheduler.cancel);
}

/// iOS local notifications. Permission is requested lazily, at the first reminder (that is,
/// after the player planted something), not at app launch.
class LocalNotificationScheduler implements NotificationScheduler {
  static const _id = 1;
  final FlutterLocalNotificationsPlugin _plugin;
  LocalNotificationScheduler([FlutterLocalNotificationsPlugin? plugin]) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  Future<void>? _started;
  Future<void>? _asked;

  /// Runs [action] once and shares the result; a failed one may be tried again.
  static Future<void> _retryable(Future<void> Function() action, void Function() forget) async {
    try {
      await action();
    } catch (_) {
      forget();
      rethrow;
    }
  }

  Future<void> _start() => _started ??= _retryable(() async {
        tzdata.initializeTimeZones();
        await _plugin.initialize(
          settings: const InitializationSettings(
            iOS: DarwinInitializationSettings(
              requestAlertPermission: false,
              requestSoundPermission: false,
              requestBadgePermission: false,
            ),
          ),
        );
      }, () => _started = null);

  Future<void> _askPermission() => _asked ??= _retryable(() async {
        await _plugin
            .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
            ?.requestPermissions(alert: true, sound: true, badge: true);
      }, () => _asked = null);

  /// Also removes a reminder left by an earlier run of the app.
  @override
  Future<void> cancel() async {
    await _start();
    await _plugin.cancel(id: _id);
  }

  @override
  Future<void> scheduleIn(Duration delay, {required String title, required String body}) async {
    await _start();
    await _askPermission();
    await _plugin.zonedSchedule(
      id: _id,
      // An absolute instant, so the device time zone does not matter.
      scheduledDate: tz.TZDateTime.now(tz.UTC).add(delay),
      notificationDetails: const NotificationDetails(iOS: DarwinNotificationDetails()),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: title,
      body: body,
    );
  }
}
