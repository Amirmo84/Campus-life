import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/reminders.dart';
import '../../../providers.dart';

/// Notification settings (Product Overview §7): which reminders to send and
/// the default reminder time, plus exact-timing permission and a test.
class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final settings = ref.watch(reminderSettingsProvider);
    final permissions = ref.watch(notificationPermissionsProvider).value;
    void save(ReminderSettings next) => saveReminderSettings(ref, next);

    Widget toggle(
      String title,
      bool value,
      ReminderSettings Function(bool) f,
    ) => SwitchListTile(
      title: Text(title),
      value: value,
      onChanged: settings.enabled ? (v) => save(f(v)) : null,
    );

    return Scaffold(
      appBar: AppBar(title: Text(s.notificationSettings)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Space.s16, Space.s8, Space.s16, 32),
        children: [
          Card(
            clipBehavior: Clip.antiAlias,
            child: SwitchListTile(
              secondary: Icon(
                CupertinoIcons.bell,
                color: scheme.primary,
              ),
              title: Text(
                s.notificationsEnabled,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              value: settings.enabled,
              onChanged: (v) => save(settings.copyWith(enabled: v)),
            ),
          ),
          const SizedBox(height: Space.s12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                toggle(
                  s.remindAssignments,
                  settings.assignments,
                  (v) => settings.copyWith(assignments: v),
                ),
                toggle(
                  s.remindPhases,
                  settings.phases,
                  (v) => settings.copyWith(phases: v),
                ),
                toggle(
                  s.remindExams,
                  settings.exams,
                  (v) => settings.copyWith(exams: v),
                ),
                toggle(
                  s.remindEvents,
                  settings.events,
                  (v) => settings.copyWith(events: v),
                ),
                toggle(
                  s.remindClasses,
                  settings.classes,
                  (v) => settings.copyWith(classes: v),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.s12),
          DropdownButtonFormField<int>(
            initialValue: settings.leadMinutes,
            isExpanded: true,
            decoration: InputDecoration(labelText: s.defaultReminderTime),
            items: [
              for (final m in ReminderSettings.leadOptions)
                DropdownMenuItem(value: m, child: Text(s.beforeLead(m))),
            ],
            onChanged: settings.enabled
                ? (m) => save(settings.copyWith(leadMinutes: m))
                : null,
          ),
          const SizedBox(height: Space.s12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: Icon(CupertinoIcons.timer, color: scheme.primary),
              title: Text(s.exactAlarms),
              subtitle: Text(s.exactAlarmsHint),
              trailing: permissions == null
                  ? null
                  : permissions.exact
                  ? Text(
                      s.exactAlarmsOn,
                      style: TextStyle(color: context.appColors.success),
                    )
                  : TextButton(
                      onPressed: () async {
                        await ref
                            .read(notificationGatewayProvider)
                            .requestExact();
                        ref.invalidate(notificationPermissionsProvider);
                      },
                      child: Text(s.allow),
                    ),
            ),
          ),
          const SizedBox(height: Space.s16),
          OutlinedButton.icon(
            onPressed: () async {
              final gateway = ref.read(notificationGatewayProvider);
              if (!await gateway.notificationsAllowed()) {
                await gateway.requestPermission();
                ref.invalidate(notificationPermissionsProvider);
              }
              await ref
                  .read(reminderSyncProvider)
                  .sendTest(ref.read(localeProvider).languageCode);
            },
            icon: const Icon(CupertinoIcons.paperplane),
            label: Text(s.sendTestNotification),
          ),
          const SizedBox(height: Space.s16),
          Text(
            s.batteryTip,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
