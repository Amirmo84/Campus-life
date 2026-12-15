import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'data/database.dart';
import 'providers.dart';
import 'services/app_lock.dart';
import 'services/notifications.dart';
import 'ui/navigation.dart';
import 'ui/screens/lock/lock_screen.dart';
import 'ui/screens/onboarding/onboarding_screen.dart';
import 'ui/screens/onboarding/splash_screen.dart';
import 'ui/shell.dart';
import 'ui/widgets/apple.dart';

/// Start-up, in three stages:
/// 1. The native splash (logo on the app background) stays up while the
///    database opens and saved settings are read — quick.
/// 2. The designed splash shows, already in the saved theme and language,
///    while notifications are set up (at least [_minSplash]).
/// 3. It fades into onboarding (fresh installs) or the app.
Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: binding);
  final db = AppDatabase();
  final settings = await db.getAllSettings();
  runApp(_Bootstrap(db: db, settings: settings));
}

const _minSplash = Duration(milliseconds: 1200);

class _Bootstrap extends StatefulWidget {
  const _Bootstrap({required this.db, required this.settings});
  final AppDatabase db;
  final Map<String, String> settings;

  @override
  State<_Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<_Bootstrap> {
  ({
    NotificationGateway notifications,
    Map<String, String> settings,
    String? launchPayload,
  })?
  _ready;

  @override
  void initState() {
    super.initState();
    // The designed splash is ready to paint: hand over from the native one.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => FlutterNativeSplash.remove(),
    );
    _start();
  }

  Future<void> _start() async {
    final db = widget.db;
    final settings = {...widget.settings};
    final minDelay = Future<void>.delayed(_minSplash);

    // Existing installs (they already have a semester) skip onboarding.
    if (settings[OnboardingNotifier.key] != 'true' &&
        await db.select(db.semesters).get().then((s) => s.isNotEmpty)) {
      settings[OnboardingNotifier.key] = 'true';
      await db.setSetting(OnboardingNotifier.key, 'true');
    }

    // A failure here must never stop the app from opening.
    final NotificationGateway notifications = PluginNotificationGateway();
    String? launchPayload;
    try {
      await notifications.init(onTap: (p) => openReminderTarget(p, db));
      launchPayload = await notifications.launchPayload();
    } catch (e) {
      debugPrint('Notification setup failed: $e');
    }

    await minDelay;
    if (!mounted) return;
    setState(
      () => _ready = (
        notifications: notifications,
        settings: settings,
        launchPayload: launchPayload,
      ),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final payload = _ready?.launchPayload;
      if (payload != null) await openReminderTarget(payload, db);
      // After onboarding, the prompt waits until onboarding finishes.
      if (settings[OnboardingNotifier.key] == 'true') {
        await requestNotificationPermissionOnce(db, notifications);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ready = _ready;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: ready == null
          ? _SplashApp(settings: widget.settings)
          : ProviderScope(
              key: const ValueKey('app'),
              overrides: [
                databaseProvider.overrideWithValue(widget.db),
                initialSettingsProvider.overrideWithValue(ready.settings),
                notificationGatewayProvider.overrideWithValue(
                  ready.notifications,
                ),
                biometricGatewayProvider.overrideWithValue(
                  LocalAuthBiometricGateway(),
                ),
              ],
              child: const CampusLifeApp(),
            ),
    );
  }
}

/// The designed splash in the saved theme and language (no providers yet).
class _SplashApp extends StatelessWidget {
  const _SplashApp({required this.settings});
  final Map<String, String> settings;

  @override
  Widget build(BuildContext context) {
    final mode = switch (settings[SettingKeys.themeMode]) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    final fa = (settings[SettingKeys.locale] ?? 'fa') == 'fa';
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(fa: fa),
      darkTheme: AppTheme.dark(fa: fa),
      themeMode: mode,
      locale: Locale(fa ? 'fa' : 'en'),
      supportedLocales: const [Locale('fa'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const SplashScreen(),
    );
  }
}

class CampusLifeApp extends ConsumerWidget {
  const CampusLifeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keep scheduled reminders in step with the data while the app runs.
    ref.listen(reminderSchedulerProvider, (_, _) {});
    final locale = ref.watch(localeProvider);
    final fa = locale.languageCode == 'fa';
    return MaterialApp(
      title: 'CampusLife',
      navigatorKey: appNavigatorKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(fa: fa),
      darkTheme: AppTheme.dark(fa: fa),
      themeMode: ref.watch(themeModeProvider),
      // Light/dark eases over rather than flashing.
      themeAnimationDuration: const Duration(milliseconds: 350),
      scrollBehavior: const AppScrollBehavior(),
      // 'fa' → RTL layout automatically; 'en' → LTR.
      locale: locale,
      supportedLocales: const [Locale('fa'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // With a PIN set, the app opens on the lock screen, above the home
      // route, so nothing shows before it's unlocked.
      onGenerateRoute: (_) => _homeRoute(),
      onGenerateInitialRoutes: (_) => [
        _homeRoute(),
        if (ref.read(appLockedProvider)) lockRoute(),
      ],
      builder: (context, child) => AppLockGate(child: child!),
    );
  }

  static Route<void> _homeRoute() =>
      MaterialPageRoute(builder: (_) => const _Home());
}

/// Onboarding on a fresh install, then the app.
class _Home extends ConsumerWidget {
  const _Home();

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(onboardingDoneProvider)
      ? const AppShell()
      : const OnboardingScreen();
}
