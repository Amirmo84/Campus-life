import 'dart:convert';

import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/data/backup.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/providers.dart';
import 'package:campus_life/services/backup_files.dart';
import 'package:campus_life/ui/screens/profile_screen.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A valid 1×1 PNG.
final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

class _FakePicker implements PhotoPicker {
  int? askedMaxSide;

  @override
  Future<Uint8List?> pick({int maxSide = 1600}) async {
    askedMaxSide = maxSide;
    return png;
  }
}

void main() {
  test('the photo is decoded from settings; a damaged one is ignored', () {
    Uint8List? photoFor(Map<String, String> settings) {
      final c = ProviderContainer(
        overrides: [
          settingsProvider.overrideWithValue(AsyncValue.data(settings)),
        ],
      );
      addTearDown(c.dispose);
      return c.read(profilePhotoProvider);
    }

    expect(photoFor({}), isNull);
    expect(photoFor({SettingKeys.photo: base64Encode(png)}), png);
    expect(photoFor({SettingKeys.photo: '%%%'}), isNull);
  });

  test('backups carry the profile photo', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.setSettings({
      SettingKeys.name: 'Sara Ahmadi',
      SettingKeys.photo: base64Encode(png),
    });
    final json = await Backup.exportJson(db);
    final other = AppDatabase(NativeDatabase.memory());
    addTearDown(other.close);
    await Backup.restore(other, Backup.parse(json));
    expect(
      (await other.getAllSettings())[SettingKeys.photo],
      base64Encode(png),
    );
  });

  group('profile screen', () {
    late AppDatabase db;
    late _FakePicker picker;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      picker = _FakePicker();
    });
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

    Future<void> pump(WidgetTester tester, Map<String, String> settings) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      await tester.runAsync(() => db.setSettings(settings));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            initialSettingsProvider.overrideWithValue(settings),
            photoPickerProvider.overrideWithValue(picker),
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
      expect(tester.takeException(), isNull);
    }

    Future<void> unmount(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }

    bool cardShowsPhoto(WidgetTester tester) =>
        tester
            .widget<CircleAvatar>(
              find.descendant(
                of: find.byType(ProfileAvatar).first,
                matching: find.byType(CircleAvatar),
              ),
            )
            .foregroundImage !=
        null;

    testWidgets('add a photo, then remove it', (tester) async {
      await pump(tester, {SettingKeys.name: 'Sara Ahmadi'});
      expect(find.text('SA'), findsOneWidget); // initials until a photo
      expect(cardShowsPhoto(tester), isFalse);

      await tester.tap(find.text('Sara Ahmadi'));
      await settle(tester);
      await tester.tap(find.text('Add photo'));
      await settle(tester);
      expect(picker.askedMaxSide, profilePhotoMaxSide);
      expect(find.text('Remove photo'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await settle(tester);

      final saved = await tester.runAsync(db.getAllSettings);
      expect(saved![SettingKeys.photo], base64Encode(png));
      expect(saved[SettingKeys.name], 'Sara Ahmadi'); // the rest is kept
      expect(cardShowsPhoto(tester), isTrue);

      await tester.tap(find.text('Sara Ahmadi'));
      await settle(tester);
      await tester.tap(find.text('Remove photo'));
      await settle(tester);
      expect(find.text('Add photo'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await settle(tester);

      final again = await tester.runAsync(db.getAllSettings);
      expect(again!.containsKey(SettingKeys.photo), isFalse);
      expect(cardShowsPhoto(tester), isFalse);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('editing other fields keeps the photo', (tester) async {
      await pump(tester, {
        SettingKeys.name: 'Sara Ahmadi',
        SettingKeys.photo: base64Encode(png),
      });
      expect(cardShowsPhoto(tester), isTrue);
      await tester.tap(find.text('Sara Ahmadi'));
      await settle(tester);
      expect(find.text('Change photo'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Sara Ahmadi'),
        'Sara Karimi',
      );
      await tester.tap(find.text('Save'));
      await settle(tester);
      final saved = await tester.runAsync(db.getAllSettings);
      expect(saved![SettingKeys.photo], base64Encode(png));
      expect(saved[SettingKeys.name], 'Sara Karimi');
      expect(picker.askedMaxSide, isNull); // never opened the picker
      await unmount(tester);
    });
  });
}
