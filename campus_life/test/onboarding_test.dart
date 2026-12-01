import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/main.dart';
import 'package:campus_life/providers.dart';
import 'package:campus_life/ui/screens/onboarding/splash_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(
    () => db.close().timeout(const Duration(seconds: 2), onTimeout: () {}),
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpApp(
    WidgetTester tester, {
    Map<String, String> settings = const {},
    Size size = const Size(1080, 2400),
    double dpr = 2.625,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          initialSettingsProvider.overrideWithValue(settings),
        ],
        child: const CampusLifeApp(),
      ),
    );
    await settle(tester);
  }

  /// Unmount (cancels drift streams and the reminder timer) and flush.
  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  }

  Future<Map<String, String>> saved(WidgetTester tester) async =>
      (await tester.runAsync(db.getAllSettings))!;

  testWidgets('full flow: switch to English and dark, then start', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text('کمپس‌لایف'), findsOneWidget);

    await tester.tap(find.text('شروع'));
    await settle(tester);
    expect(find.text('زبان و پوسته'), findsOneWidget);

    // Choices apply live: the page itself switches to English.
    await tester.tap(find.text('English'));
    await settle(tester);
    expect(find.text('Language & theme'), findsOneWidget);
    await tester.tap(find.text('Dark'));
    await settle(tester);

    await tester.tap(find.text('Start using'));
    await settle(tester);
    expect(find.text('Home'), findsOneWidget); // in the app, in English

    final s = await saved(tester);
    expect(s[OnboardingNotifier.key], 'true');
    expect(s[SettingKeys.locale], 'en');
    expect(s[SettingKeys.themeMode], 'dark');
    expect(s['notif.asked'], 'true'); // permission asked after onboarding
    await finish(tester);
  });

  testWidgets('skip keeps the defaults', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('ورود بدون تنظیمات'));
    await settle(tester);
    expect(find.text('خانه'), findsOneWidget);
    final s = await saved(tester);
    expect(s[OnboardingNotifier.key], 'true');
    expect(s[SettingKeys.locale], isNull);
    await finish(tester);
  });

  testWidgets('onboarded users go straight to the app', (tester) async {
    await pumpApp(tester, settings: {OnboardingNotifier.key: 'true'});
    expect(find.text('خانه'), findsOneWidget);
    expect(find.text('شروع'), findsNothing);
    await finish(tester);
  });

  const phones = {
    '411dp': (Size(1080, 2400), 2.625),
    '360dp': (Size(1080, 2280), 3.0),
  };
  for (final MapEntry(key: phone, value: (size, dpr)) in phones.entries) {
    for (final lang in ['fa', 'en']) {
      testWidgets('both pages fit ($lang, $phone)', (tester) async {
        await pumpApp(
          tester,
          settings: {SettingKeys.locale: lang},
          size: size,
          dpr: dpr,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(lang == 'fa' ? 'شروع' : 'Get started'));
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(
          find.text(lang == 'fa' ? 'شروع استفاده' : 'Start using'),
          findsOneWidget,
        );
        await finish(tester);
      });
    }
  }

  for (final lang in ['fa', 'en']) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('splash renders ($lang, ${mode.name})', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: mode,
            locale: Locale(lang),
            supportedLocales: const [Locale('fa'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const SplashScreen(),
          ),
        );
        // The progress bar animates forever, so pump a fixed time.
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        expect(find.text('CampusLife'), findsOneWidget);
        expect(
          find.text(lang == 'fa' ? 'در حال بارگذاری...' : 'Loading…'),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
