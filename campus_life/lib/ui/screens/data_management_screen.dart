import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/dates.dart';
import '../../data/backup.dart';
import '../../providers.dart';

/// Data management (design SCR_09): local storage status, JSON backup
/// export and restore (DATABASE_SCHEMA.md §3).
class DataManagementScreen extends ConsumerStatefulWidget {
  const DataManagementScreen({super.key});

  @override
  ConsumerState<DataManagementScreen> createState() =>
      _DataManagementScreenState();
}

class _DataManagementScreenState extends ConsumerState<DataManagementScreen> {
  bool _busy = false;

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  /// Records the result in the notification history (and shows it), if
  /// notifications are on.
  Future<void> _announce(String title, String body) async {
    if (!ref.read(reminderSettingsProvider).enabled) return;
    try {
      await ref
          .read(reminderSyncProvider)
          .showNow(
            ref.read(localeProvider).languageCode,
            title: title,
            body: body,
          );
    } catch (e) {
      debugPrint('Backup notification failed: $e');
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() => _run(() async {
    final s = S.of(context);
    final name = Backup.fileName(DateTime.now());
    final json = await Backup.exportJson(ref.read(databaseProvider));
    final bool saved;
    try {
      saved = await ref.read(backupFilesProvider).save(name, json);
    } on PlatformException catch (e) {
      debugPrint('Backup save failed: $e');
      if (mounted) _snack(s.fileAccessFailed);
      return;
    }
    if (!saved || !mounted) return;
    _snack(s.backupSaved);
    await _announce(s.backupSuccessTitle, s.backupSuccessBody(name));
  });

  Future<void> _restore() => _run(() async {
    final s = S.of(context);
    final String? text;
    try {
      text = await ref.read(backupFilesProvider).open();
    } on PlatformException catch (e) {
      debugPrint('Backup open failed: $e');
      if (mounted) _snack(s.fileAccessFailed);
      return;
    }
    if (text == null || !mounted) return;

    final BackupData data;
    try {
      data = Backup.parse(text);
    } on BackupFormatException catch (e) {
      debugPrint('$e');
      _snack(s.invalidBackup);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.restoreConfirmTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              Dates.digits(
                s.restoreConfirmBody(
                  data.semesters.length,
                  data.courseCount,
                  data.assignmentCount,
                ),
                s.isFa,
              ),
            ),
            if (data.exportedAt != null) ...[
              const SizedBox(height: Space.s12),
              Text(
                s.backupDate(
                  Dates.dayMonthYear(data.exportedAt!.toLocal(), s.isFa),
                ),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 13,
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.restore),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await Backup.restore(ref.read(databaseProvider), data);
    if (!mounted) return;
    _snack(s.restoreSuccessTitle);
    await _announce(s.restoreSuccessTitle, s.restoreSuccessBody);
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final fa = s.isFa;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final stats = ref.watch(dataStatsProvider).value;

    final titleStyle = Theme.of(context).textTheme.titleSmall
        ?.copyWith(fontWeight: FontWeight.w700);
    final mutedStyle = TextStyle(color: scheme.onSurfaceVariant, fontSize: 13);

    // Teal privacy banner (design: #F0FDFA / #0D9488 / #0F766E).
    final tealBg = dark ? const Color(0xFF042F2E) : const Color(0xFFF0FDFA);
    final tealBorder = dark ? const Color(0xFF14B8A6) : const Color(0xFF0D9488);
    final tealText = dark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E);

    Widget section({
      required String title,
      String? hint,
      required Widget child,
    }) => Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: titleStyle),
            if (hint != null) ...[
              const SizedBox(height: Space.s4),
              Text(hint, style: mutedStyle),
            ],
            const SizedBox(height: Space.s12),
            child,
          ],
        ),
      ),
    );

    const buttonSize = Size.fromHeight(44);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(s.dataManagement),
            Text(
              s.dataManagementSubtitle,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Space.s16, Space.s16, Space.s16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(Space.s16),
            decoration: BoxDecoration(
              color: tealBg,
              border: Border.all(color: tealBorder),
              borderRadius: BorderRadius.circular(Radii.md),
            ),
            child: Row(
              children: [
                Icon(CupertinoIcons.shield, color: tealText),
                const SizedBox(width: Space.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.localPrivacy,
                        style: TextStyle(
                          color: tealText,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s.localPrivacyBody,
                        style: TextStyle(color: tealText, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.s16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Space.s16),
              child: Row(
                children: [
                  Icon(CupertinoIcons.archivebox, color: scheme.primary),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.storageStatus, style: titleStyle),
                        const SizedBox(height: Space.s4),
                        Text(
                          stats == null
                              ? '…'
                              : Dates.digits(
                                  s.storageLine(
                                    s.fileSize(stats.bytes),
                                    stats.courses,
                                    stats.assignments,
                                  ),
                                  fa,
                                ),
                          style: mutedStyle,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.s16),
          section(
            title: s.exportBackup,
            hint: s.exportBackupHint,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: buttonSize),
              onPressed: _busy ? null : _export,
              icon: const Icon(CupertinoIcons.square_arrow_down),
              label: Text(s.downloadJson),
            ),
          ),
          const SizedBox(height: Space.s16),
          section(
            title: s.restoreData,
            hint: s.restoreDataHint,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: buttonSize),
              onPressed: _busy ? null : _restore,
              icon: const Icon(CupertinoIcons.square_arrow_up),
              label: Text(s.chooseJson),
            ),
          ),
        ],
      ),
    );
  }
}
