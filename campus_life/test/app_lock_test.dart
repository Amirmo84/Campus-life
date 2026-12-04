import 'dart:convert';
import 'dart:math';

import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/data/backup.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/main.dart';
import 'package:campus_life/providers.dart';
import 'package:campus_life/services/app_lock.dart';
import 'package:campus_life/ui/screens/lock/lock_screen.dart';
import 'package:campus_life/ui/screens/profile_screen.dart';
import 'package:campus_life/ui/shell.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Settings for a phone whose PIN is 1234.
Map<String, String> lockedSettings({bool biometric = false}) {
  const salt = 'test-salt';
  return {
    'onboarding.done': 'true',
    SettingKeys.locale: 'en',
    LockKeys.salt: salt,
    LockKeys.pinHash: hashPin('1234', salt),
    if (biometric) LockKeys.biometric: 'true',
  };
}

class FakeBiometrics implements BiometricGateway {
  FakeBiometrics({this.succeed = true});
  bool succeed;
  int prompts = 0;
  @override
  Future<bool> available() async => true;
  @override
  Future<bool> authenticate(String reason) async {
    prompts++;
    return succeed;
  }
}

void main() {
  group('PIN storage', () {
    test('only a salted hash is kept, and it verifies', () {
      final salt = newSalt(Random(1));
      final hash = hashPin('1234', salt);
      expect(hash, isNot(contains('1234')));
      expect(hash, hashPin('1234', salt)); // deterministic
      expect(hash, isNot(hashPin('1234', newSalt(Random(2))))); // salted

      final settings = LockSettings.fromSettings({
        LockKeys.salt: salt,
        LockKeys.pinHash: hash,
      });
      expect(settings.enabled, isTrue);
      expect(settings.verify('1234'), isTrue);
      expect(settings.verify('4321'), isFalse);
    });

    test('fingerprint only counts while a PIN is set', () {
      expect(
        LockSettings.fromSettings({LockKeys.biometric: 'true'})
            .biometricEnabled,
        isFalse,
      );
      expect(
        LockSettings.fromSettings(lockedSettings(biometric: true))
            .biometricEnabled,
        isTrue,
      );
    });

    test('save, change and clear in the database', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await saveLockPin(db, '1111');
      var s = LockSettings.fromSettings(await db.getAllSettings());
      expect(s.verify('1111'), isTrue);
      await saveLockPin(db, '2222');
      s = LockSettings.fromSettings(await db.getAllSettings());
      expect((s.verify('1111'), s.verify('2222')), (false, true));
      await setBiometricLock(db, true);
      await clearLock(db);
      final all = await db.getAllSettings();
      expect(all.keys.where((k) => k.startsWith(LockKeys.prefix)), isEmpty);
    });

    test('backups never carry the lock, either way', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await db.setSettings(lockedSettings(biometric: true));
      final exported = await Backup.export(db);
      expect(
        (exported['settings'] as Map).keys.where(
          (k) => (k as String).startsWith('lock.'),
        ),
        isEmpty,
      );

      // A hand-made file that does contain a PIN can't set it.
      final data = Backup.parse(
        jsonEncode({
          'app': 'CampusLife',
          'semesters': [],
          'settings': {LockKeys.pinHash: 'x', LockKeys.salt: 'y', 'a': 'b'},
        }),
      );
      expect(data.settings, {'a': 'b'});
    });
  });

  group('lock screen in the app', () {
    late AppDatabase db;
    late DateTime now;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      now = DateTime(2026, 12, 4, 10);
    });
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
      WidgetTester tester,
      Map<String, String> settings, {
      BiometricGateway biometrics = const NoBiometricGateway(),
    }) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      await tester.runAsync(() => db.setSettings(settings));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            initialSettingsProvider.overrideWithValue(settings),
            biometricGatewayProvider.overrideWithValue(biometrics),
            lockClockProvider.overrideWithValue(() => now),
          ],
          child: const CampusLifeApp(),
        ),
      );
      await settle(tester);
    }

    Future<void> enter(WidgetTester tester, String pin) async {
      for (final d in pin.split('')) {
        await tester.tap(
          find.descendant(
            of: find.byType(PinEntryView),
            matching: find.text(d),
          ),
        );
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 200));
      await settle(tester);
    }

    Future<void> leaveAndReturn(WidgetTester tester, Duration away) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = now.add(away);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
    }

    final lockTitle = find.text('Unlock CampusLife');

    testWidgets('without a PIN the app opens directly', (tester) async {
      await pumpApp(tester, {'onboarding.done': 'true'});
      expect(lockTitle, findsNothing);
      expect(find.byType(AppShell), findsOneWidget);
      await leaveAndReturn(tester, const Duration(minutes: 5));
      expect(lockTitle, findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('opens locked; wrong PIN, back button, then unlock', (
      tester,
    ) async {
      await pumpApp(tester, lockedSettings());
      expect(tester.takeException(), isNull);
      expect(lockTitle, findsOneWidget);
      expect(find.text('Enter your 4-digit PIN'), findsOneWidget);
      expect(find.text('Unlock with fingerprint'), findsNothing);

      await enter(tester, '1111');
      expect(find.text('Wrong PIN'), findsOneWidget);
      expect(lockTitle, findsOneWidget);

      // Back doesn't pop the lock screen (it leaves the app instead).
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(lockTitle, findsOneWidget);

      await enter(tester, '1234');
      expect(lockTitle, findsNothing);
      expect(find.byType(AppShell), findsOneWidget);

      // A short trip out (file picker…) doesn't lock; a longer one does.
      await leaveAndReturn(tester, const Duration(seconds: 10));
      expect(lockTitle, findsNothing);
      await leaveAndReturn(tester, const Duration(minutes: 2));
      expect(lockTitle, findsOneWidget);
      await enter(tester, '1234');
      expect(lockTitle, findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('five wrong PINs pause input for 30 seconds', (tester) async {
      await pumpApp(tester, lockedSettings());
      for (var i = 0; i < maxPinAttempts; i++) {
        await enter(tester, '0000');
      }
      expect(find.textContaining('Too many attempts'), findsOneWidget);

      // Keys are disabled: even the right PIN does nothing now.
      await enter(tester, '1234');
      expect(lockTitle, findsOneWidget);

      now = now.add(lockoutDuration);
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('Too many attempts'), findsNothing);
      await enter(tester, '1234');
      expect(lockTitle, findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('fingerprint is offered at once and unlocks', (tester) async {
      final bio = FakeBiometrics(succeed: false);
      await pumpApp(tester, lockedSettings(biometric: true), biometrics: bio);
      expect(bio.prompts, 1); // shown automatically
      expect(lockTitle, findsOneWidget); // cancelled → still locked
      expect(find.text('Unlock with fingerprint'), findsOneWidget);

      bio.succeed = true;
      await tester.tap(find.text('Unlock with fingerprint'));
      await settle(tester);
      expect(bio.prompts, 2);
      expect(lockTitle, findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('lock screen layout', () {
    for (final lang in ['fa', 'en']) {
      for (final (theme, name) in [
        (AppTheme.light(), 'light'),
        (AppTheme.dark(), 'dark'),
      ]) {
        testWidgets('fits a small phone ($lang, $name)', (tester) async {
          tester.view.physicalSize = const Size(720, 1280); // 360×640 dp
          tester.view.devicePixelRatio = 2;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              locale: Locale(lang),
              supportedLocales: const [Locale('fa'), Locale('en')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: PinEntryView(
                title: 'T',
                message: 'M',
                onComplete: (_) {},
                onBiometric: () {},
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          // Persian digits in Persian, and the pad stays 1-2-3 left to right.
          final one = find.text(lang == 'fa' ? '۱' : '1');
          final three = find.text(lang == 'fa' ? '۳' : '3');
          expect(
            tester.getCenter(one).dx,
            lessThan(tester.getCenter(three).dx),
          );
        });
      }
    }
  });

  group('security settings in Profile', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(
      () => db.close().timeout(const Duration(seconds: 2), onTimeout: () {}),
    );

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 2; i++) {
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
      }
    }

    Future<void> enter(WidgetTester tester, String pin) async {
      for (final d in pin.split('')) {
        await tester.tap(
          find.descendant(
            of: find.byType(PinEntryView),
            matching: find.text(d),
          ),
        );
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 200));
      await settle(tester);
    }

    Future<LockSettings> saved(WidgetTester tester) async =>
        LockSettings.fromSettings((await tester.runAsync(db.getAllSettings))!);

    testWidgets('turn the PIN on (with a mismatch), change it, turn it off', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final bio = FakeBiometrics();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            biometricGatewayProvider.overrideWithValue(bio),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('en'),
            supportedLocales: const [Locale('fa'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const ProfileScreen(),
          ),
        ),
      );
      await settle(tester);
      final pinSwitch = find.widgetWithText(SwitchListTile, 'PIN lock');
      final bioSwitch = find.widgetWithText(
        SwitchListTile,
        'Fingerprint unlock',
      );
      await tester.scrollUntilVisible(bioSwitch, 200);
      expect(find.text('Turn on the PIN lock first'), findsOneWidget);
      expect(tester.widget<SwitchListTile>(bioSwitch).onChanged, isNull);

      // On: choose, mistype the confirmation, choose again.
      await tester.tap(pinSwitch);
      await settle(tester);
      expect(find.text('Choose a 4-digit PIN'), findsOneWidget);
      await enter(tester, '1234');
      expect(find.text('Enter the PIN again'), findsOneWidget);
      await enter(tester, '9999');
      expect(find.text("The PINs didn't match. Choose again"), findsOneWidget);
      await enter(tester, '2580');
      await enter(tester, '2580');
      expect(find.text('App lock is on'), findsOneWidget);
      expect((await saved(tester)).verify('2580'), isTrue);

      // Fingerprint: checked once before it's turned on.
      await tester.scrollUntilVisible(bioSwitch, 200);
      await tester.tap(bioSwitch);
      await settle(tester);
      expect(bio.prompts, 1);
      expect((await saved(tester)).biometricEnabled, isTrue);

      // Change: needs the current PIN first.
      await tester.tap(find.text('Change PIN'));
      await settle(tester);
      expect(find.text('Enter your current PIN'), findsOneWidget);
      await enter(tester, '1111');
      expect(find.text('Wrong PIN'), findsOneWidget);
      await enter(tester, '2580');
      await enter(tester, '7777');
      await enter(tester, '7777');
      expect(find.text('PIN changed'), findsOneWidget);
      expect((await saved(tester)).verify('7777'), isTrue);

      // Off: closing the PIN check leaves it on; the right PIN turns it off.
      await tester.tap(pinSwitch);
      await settle(tester);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await settle(tester);
      expect((await saved(tester)).enabled, isTrue);
      await tester.tap(pinSwitch);
      await settle(tester);
      await enter(tester, '7777');
      expect(find.text('App lock is off'), findsOneWidget);
      final off = await saved(tester);
      expect((off.enabled, off.biometricEnabled), (false, false));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
