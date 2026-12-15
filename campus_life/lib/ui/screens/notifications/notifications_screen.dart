import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../data/database.dart';
import '../../../domain/reminders.dart';
import '../../../providers.dart';
import '../../navigation.dart';
import '../../widgets/common.dart';
import 'notification_settings_screen.dart';

/// Reminders & notifications (design SCR_07): upcoming reminders and the
/// recent history, as cards with a colored "time left / ago" label.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final log = ref.watch(notificationLogProvider).value ?? const [];
    final upcoming = nextReminderPerItem(log, now);
    final recent = log
        .where(
          (n) =>
              !n.fireAt.isAfter(now) &&
              n.fireAt.isAfter(now.subtract(const Duration(days: 7))),
        )
        .toList();
    final permissions = ref.watch(notificationPermissionsProvider).value;
    final enabled = ref.watch(reminderSettingsProvider).enabled;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(s.notificationsTitle),
            Text(
              s.notificationsSubtitle,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: s.notificationSettings,
            icon: const Icon(CupertinoIcons.slider_horizontal_3),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const NotificationSettingsScreen(),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Space.s16, Space.s8, Space.s16, 32),
        children: [
          if (permissions != null && !permissions.allowed)
            _PermissionBanner(
              onAllow: () async {
                await ref.read(notificationGatewayProvider).requestPermission();
                ref.invalidate(notificationPermissionsProvider);
              },
            ),
          SectionHeader(s.upcomingReminders),
          if (upcoming.isEmpty || !enabled)
            EmptyHint(s.noReminders, icon: CupertinoIcons.bell)
          else
            for (final n in upcoming)
              _NotificationCard(entry: n, now: now, upcoming: true),
          if (recent.isNotEmpty) ...[
            SectionHeader(s.recentNotifications),
            for (final n in recent)
              _NotificationCard(entry: n, now: now, upcoming: false),
          ],
        ],
      ),
    );
  }
}

/// Upcoming reminders, one card per item (an exam has three reminders; the
/// design shows the item once). Keeps each item's next reminder.
List<LoggedNotification> nextReminderPerItem(
  List<LoggedNotification> log,
  DateTime now,
) {
  final byItem = <int, LoggedNotification>{};
  for (final n in log) {
    if (!n.fireAt.isAfter(now)) continue;
    // Notification ids are kind × 10,000,000 + row id × 100 + slot, so
    // id ~/ 100 identifies the item.
    final item = n.notificationId ~/ 100;
    final current = byItem[item];
    if (current == null || n.fireAt.isBefore(current.fireAt)) byItem[item] = n;
  }
  return byItem.values.toList()..sort((a, b) => a.fireAt.compareTo(b.fireAt));
}

/// Icon and accent color per kind, matching the calendar's colors.
(IconData, Color) kindStyle(BuildContext context, String kind) {
  final scheme = Theme.of(context).colorScheme;
  final colors = context.appColors;
  return switch (kind) {
    'assignment' => (CupertinoIcons.doc_text, colors.warning),
    'phase' => (CupertinoIcons.square_stack_3d_down_right, scheme.secondary),
    'exam' => (CupertinoIcons.question_square, scheme.tertiary),
    'event' => (CupertinoIcons.sparkles, scheme.primary),
    'classSession' => (CupertinoIcons.clock, scheme.primary),
    _ => (CupertinoIcons.checkmark_circle, colors.success),
  };
}

/// "15 min" / "in 3 h" / "2 days left" for upcoming; "yesterday" / "3 h ago"
/// for history.
String timeLabel(S s, LoggedNotification n, DateTime now, bool upcoming) {
  String digits(String x) => Dates.digits(x, s.isFa);
  if (upcoming) {
    // Time left until the thing itself (deadline, exam…), as in the design.
    final target = n.subjectAt ?? n.fireAt;
    final minutes = target.difference(now).inMinutes;
    if (minutes < 60) return digits(s.inMinutes(minutes.clamp(1, 59)));
    final days = Dates.daysUntil(target, now);
    if (days == 0) return digits(s.inHours(minutes ~/ 60));
    return digits(s.daysLeftShort(days));
  }
  final minutes = now.difference(n.fireAt).inMinutes;
  if (minutes < 1) return s.justNow;
  if (minutes < 60) return digits(s.minutesAgo(minutes));
  final days = Dates.daysUntil(now, n.fireAt);
  if (days == 0) return digits(s.hoursAgo(minutes ~/ 60));
  if (days == 1) return s.yesterday;
  return digits(s.daysAgo(days));
}

class _NotificationCard extends ConsumerWidget {
  const _NotificationCard({
    required this.entry,
    required this.now,
    required this.upcoming,
  });
  final LoggedNotification entry;
  final DateTime now;
  final bool upcoming;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final (icon, color) = kindStyle(context, entry.kind);
    final hasTarget = ReminderTarget.decode(entry.target) != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s8),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: hasTarget
              ? () =>
                    openReminderTarget(entry.target, ref.read(databaseProvider))
              : null,
          child: Padding(
            padding: const EdgeInsets.all(Space.s12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(Radii.md),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: Space.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        entry.body,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Space.s8),
                Text(
                  timeLabel(s, entry, now, upcoming),
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PermissionBanner extends StatelessWidget {
  const _PermissionBanner({required this.onAllow});
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final colors = context.appColors;
    return Container(
      margin: const EdgeInsets.only(top: Space.s8),
      padding: const EdgeInsets.all(Space.s12),
      decoration: BoxDecoration(
        color: colors.extendedBg,
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      child: Row(
        children: [
          Icon(CupertinoIcons.bell_slash, color: colors.extendedFg),
          const SizedBox(width: Space.s8),
          Expanded(
            child: Text(
              s.permissionDenied,
              style: TextStyle(color: colors.extendedFg),
            ),
          ),
          TextButton(onPressed: onAllow, child: Text(s.allow)),
        ],
      ),
    );
  }
}
