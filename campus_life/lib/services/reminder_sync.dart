import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';

import '../core/l10n/strings.dart';
import '../data/database.dart';
import '../domain/agenda.dart';
import '../domain/reminders.dart';
import 'notifications.dart';

/// Turns the current data into scheduled notifications: plans the
/// reminders, replaces every pending notification with the plan, and
/// mirrors the plan in the notification log (the "upcoming" list).
class ReminderSync {
  ReminderSync(this.db, this.gateway);

  final AppDatabase db;
  final NotificationGateway gateway;

  /// Returns the plan that was scheduled.
  Future<List<PlannedReminder>> sync({
    required AgendaSource source,
    required ReminderSettings settings,
    required String languageCode,
    DateTime? now,
  }) async {
    final at = now ?? DateTime.now();
    final s = S.forLanguage(languageCode);
    final plan = planReminders(source, settings, at, s);

    // Exact alarms when the user allowed them; otherwise Android may deliver
    // a few minutes late but still delivers.
    final exact = await gateway.canScheduleExact();
    final channel = (name: s.channelName, description: s.channelDescription);

    await gateway.cancelPending();
    for (final r in plan) {
      try {
        await gateway.schedule(
          id: r.id,
          at: r.fireAt,
          title: r.title,
          body: r.body,
          exact: exact,
          channel: channel,
          payload: r.target?.encode(),
        );
      } catch (e) {
        // One bad entry must not stop the rest from being scheduled.
        debugPrint('Could not schedule reminder ${r.id}: $e');
      }
    }

    await db.replaceUpcomingNotifications([
      for (final r in plan)
        NotificationLogCompanion.insert(
          notificationId: r.id,
          kind: r.kind.name,
          title: r.title,
          body: r.body,
          fireAt: r.fireAt,
          subjectAt: Value(r.subjectAt),
          target: Value(r.target?.encode()),
        ),
    ], now: at);
    return plan;
  }

  /// Shows a notification right away and records it in the history.
  Future<void> sendTest(String languageCode) {
    final s = S.forLanguage(languageCode);
    return showNow(
      languageCode,
      title: s.testNotificationTitle,
      body: s.testNotificationBody,
    );
  }

  /// Shows a system notification (test, backup result…) right away and
  /// records it in the history.
  Future<void> showNow(
    String languageCode, {
    required String title,
    required String body,
  }) async {
    final s = S.forLanguage(languageCode);
    final now = DateTime.now();
    final id = 90000000 + now.millisecondsSinceEpoch % 1000000;
    await gateway.showNow(
      id: id,
      title: title,
      body: body,
      channel: (name: s.channelName, description: s.channelDescription),
    );
    await db.logNotification(
      NotificationLogCompanion.insert(
        notificationId: id,
        kind: ReminderKind.system.name,
        title: title,
        body: body,
        fireAt: now,
      ),
    );
  }
}
