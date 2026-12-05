import 'dart:io';

import 'support/old_schema.dart';

import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/providers.dart';
import 'package:campus_life/ui/screens/profile_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('schema migration', () {
    test(
      'a v1 database (no settings table) upgrades to v2 and keeps data',
      () async {
        final dir = Directory.systemTemp.createTempSync('campuslife_mig');
        addTearDown(() => dir.deleteSync(recursive: true));
        final file = File('${dir.path}/db.sqlite');

        // Build a database, then turn it back into a v1 one, like the copy
        // already installed on a phone before this update.
        var db = AppDatabase(NativeDatabase(file));
        await db.startNewSemester(
          title: 'Fall',
          start: DateTime(2026, 9, 1),
          end: DateTime(2027, 1, 1),
        );
        await downgradeToV3(db);
        await db.customStatement('DROP TABLE app_settings');
        await db.customStatement('DROP TABLE notification_log');
        await db.customStatement('PRAGMA user_version = 1');
        await db.close();

        db = AppDatabase(NativeDatabase(file));
        expect((await db.watchActiveSemester().first)!.title, 'Fall');
        await db.setSetting(SettingKeys.locale, 'en');
        expect(await db.getAllSettings(), {SettingKeys.locale: 'en'});
        await db.close();
      },
    );
  });

  group('settings', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    test('set, overwrite and remove', () async {
      await db.setSetting('a', '1');
      await db.setSetting('a', '2');
      await db.setSetting('b', '3');
      expect(await db.getAllSettings(), {'a': '2', 'b': '3'});
      await db.setSetting('a', null);
      expect(await db.getAllSettings(), {'b': '3'});
    });

    test(
      'theme and language start from saved values and persist changes',
      () async {
        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            initialSettingsProvider.overrideWithValue({
              SettingKeys.themeMode: 'dark',
              SettingKeys.locale: 'en',
            }),
          ],
        );
        addTearDown(container.dispose);

        expect(container.read(themeModeProvider), ThemeMode.dark);
        expect(container.read(localeProvider), const Locale('en'));

        container.read(themeModeProvider.notifier).set(ThemeMode.light);
        container.read(localeProvider.notifier).set(const Locale('fa'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(await db.getAllSettings(), {
          SettingKeys.themeMode: 'light',
          SettingKeys.locale: 'fa',
        });
      },
    );

    test('defaults: system theme, Persian', () {
      final container = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);
      expect(container.read(themeModeProvider), ThemeMode.system);
      expect(container.read(localeProvider), const Locale('fa'));
    });
  });

  group('StudentProfile', () {
    test('first name and initials', () {
      const p = StudentProfile(name: '  Hossein   Ahmadi ');
      expect(p.firstName, 'Hossein');
      expect(p.initials, 'HA');
      expect(const StudentProfile(name: 'حسین احمدی').initials, 'ح‌ا');
      expect(const StudentProfile().initials, '');
      expect(const StudentProfile().isEmpty, isTrue);
    });
  });

  group('ProfileScreen', () {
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

    const phones = {
      '411dp': (Size(1080, 2400), 2.625),
      '360dp': (Size(1080, 2280), 3.0),
    };

    for (final MapEntry(key: phone, value: (size, dpr)) in phones.entries) {
      for (final lang in ['en', 'fa']) {
        testWidgets('fill in the profile ($lang, $phone)', (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = dpr;
          addTearDown(tester.view.reset);
          final en = lang == 'en';

          await tester.pumpWidget(
            ProviderScope(
              overrides: [databaseProvider.overrideWithValue(db)],
              child: MaterialApp(
                theme: AppTheme.light(),
                locale: Locale(lang),
                supportedLocales: const [Locale('fa'), Locale('en')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                home: const ProfileScreen(),
              ),
            ),
          );
          await settle(tester);
          expect(tester.takeException(), isNull);

          // Empty state → open the form from the card.
          await tester.tap(
            find.text(en ? 'Add your details' : 'اطلاعات خود را وارد کنید'),
          );
          await settle(tester);
          final fields = find.byType(TextField);
          await tester.enterText(fields.at(0), 'Hossein Ahmadi');
          await tester.enterText(fields.at(1), '99102345');
          await tester.enterText(fields.at(2), 'Computer Engineering');
          await tester.tap(find.text(en ? 'Save' : 'ذخیره'));
          await settle(tester);

          expect(find.text('Hossein Ahmadi'), findsOneWidget);
          expect(find.text('HA'), findsOneWidget);
          expect(
            find.text(en ? 'Student no. 99102345' : 'شماره دانشجویی: ۹۹۱۰۲۳۴۵'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
        });
      }
    }
  });
}
