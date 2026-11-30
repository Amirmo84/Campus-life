import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'data/database.dart';
import 'providers.dart';
import 'services/notifications.dart';
import 'ui/navigation.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Open the database and read settings before the first frame, so the app
  // starts directly in the saved theme and language (no flash of defaults).
  final db = AppDatabase();
  final settings = await db.getAllSettings();

  // Notifications: set up before the first frame so a tap that launched the
  // app can be handled. A failure here must never stop the app from opening.
  final NotificationGateway notifications = PluginNotificationGateway();
  String? launchPayload;
  try {
    await notifications.init(onTap: (p) => openReminderTarget(p, db));
    launchPayload = await notifications.launchPayload();
  } catch (e) {
    debugPrint('Notification setup failed: $e');
  }

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        initialSettingsProvider.overrideWithValue(settings),
        notificationGatewayProvider.overrideWithValue(notifications),
      ],
      child: const CampusLifeApp(),
    ),
  );

  WidgetsBinding.instance.addPostFrameCallback((_) async {
    if (launchPayload != null) await openReminderTarget(launchPayload, db);
    // Ask for notification permission once (Android 13+ / iOS show a prompt).
    if (settings['notif.asked'] == null) {
      await db.setSetting('notif.asked', 'true');
      try {
        await notifications.requestPermission();
      } catch (e) {
        debugPrint('Notification permission request failed: $e');
      }
    }
  });
}

class CampusLifeApp extends ConsumerWidget {
  const CampusLifeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keep scheduled reminders in step with the data while the app runs.
    ref.listen(reminderSchedulerProvider, (_, _) {});
    return MaterialApp(
      title: 'CampusLife',
      navigatorKey: appNavigatorKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      // 'fa' → RTL layout automatically; 'en' → LTR.
      locale: ref.watch(localeProvider),
      supportedLocales: const [Locale('fa'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const AppShell(),
    );
  }
}
