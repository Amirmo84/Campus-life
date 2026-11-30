import 'package:flutter/material.dart' show Color, debugPrint;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Everything the app needs from the notification system. The real
/// implementation wraps flutter_local_notifications; tests use a fake.
abstract class NotificationGateway {
  /// Sets up the plugin and time zone. [onTap] receives the payload of a
  /// notification tapped while the app is running.
  Future<void> init({required void Function(String? payload) onTap});

  /// Payload of the notification that launched the app, if any.
  Future<String?> launchPayload();

  Future<bool> notificationsAllowed();

  /// Shows Android 13+'s permission prompt (once). Returns whether allowed.
  Future<bool> requestPermission();

  /// Whether exact alarms are allowed (Android 14+ requires the user to
  /// grant it in Settings).
  Future<bool> canScheduleExact();

  /// Opens the system screen where the user can allow exact alarms.
  Future<void> requestExact();

  /// Cancels scheduled (not yet shown) notifications. Already delivered
  /// ones stay in the notification tray.
  Future<void> cancelPending();

  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required bool exact,
    required NotificationChannelText channel,
    String? payload,
  });

  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required NotificationChannelText channel,
  });
}

/// Localized name/description of the Android notification channel.
typedef NotificationChannelText = ({String name, String description});

class PluginNotificationGateway implements NotificationGateway {
  final _plugin = FlutterLocalNotificationsPlugin();

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  static const _channelId = 'reminders';

  @override
  Future<void> init({required void Function(String? payload) onTap}) async {
    tzdata.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (e) {
      // Unknown identifier: fall back to Iran, the app's primary audience.
      debugPrint('Time zone lookup failed ($e); using Asia/Tehran');
      tz.setLocalLocation(tz.getLocation('Asia/Tehran'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_notify'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) => onTap(r.payload),
    );
  }

  @override
  Future<String?> launchPayload() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp != true) return null;
    return details!.notificationResponse?.payload;
  }

  @override
  Future<bool> notificationsAllowed() async =>
      await _android?.areNotificationsEnabled() ?? true;

  @override
  Future<bool> requestPermission() async {
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      return await ios.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return await _android?.requestNotificationsPermission() ?? true;
  }

  @override
  Future<bool> canScheduleExact() async =>
      await _android?.canScheduleExactNotifications() ?? true;

  @override
  Future<void> requestExact() async => _android?.requestExactAlarmsPermission();

  @override
  Future<void> cancelPending() => _plugin.cancelAllPendingNotifications();

  NotificationDetails _details(NotificationChannelText channel) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          channel.name,
          channelDescription: channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_stat_notify',
          color: const Color(0xFF2563EB),
        ),
        iOS: const DarwinNotificationDetails(),
      );

  @override
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required bool exact,
    required NotificationChannelText channel,
    String? payload,
  }) => _plugin.zonedSchedule(
    id: id,
    scheduledDate: tz.TZDateTime.from(at, tz.local),
    notificationDetails: _details(channel),
    androidScheduleMode: exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle,
    title: title,
    body: body,
    payload: payload,
  );

  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required NotificationChannelText channel,
  }) => _plugin.show(
    id: id,
    title: title,
    body: body,
    notificationDetails: _details(channel),
  );
}

/// Does nothing; used by tests and tools that render the app off-device.
class NoopNotificationGateway implements NotificationGateway {
  const NoopNotificationGateway();
  @override
  Future<void> init({required void Function(String? payload) onTap}) async {}
  @override
  Future<String?> launchPayload() async => null;
  @override
  Future<bool> notificationsAllowed() async => true;
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<bool> canScheduleExact() async => true;
  @override
  Future<void> requestExact() async {}
  @override
  Future<void> cancelPending() async {}
  @override
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required bool exact,
    required NotificationChannelText channel,
    String? payload,
  }) async {}
  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required NotificationChannelText channel,
  }) async {}
}
