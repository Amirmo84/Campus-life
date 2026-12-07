import 'dart:convert';
import 'dart:io';

import 'package:campus_life/core/l10n/strings.dart';
import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/data/backup.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/domain/search.dart';
import 'package:campus_life/providers.dart';
import 'package:campus_life/services/backup_files.dart';
import 'package:campus_life/ui/screens/events/event_form_sheet.dart';
import 'package:campus_life/ui/screens/events/events_screen.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/old_schema.dart';

/// A valid 1×1 PNG, so Image.memory can decode it.
final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

EventsCompanion seminar({String? description}) => EventsCompanion.insert(
  title: 'AI seminar',
  category: 'seminar',
  eventDate: DateTime.now().add(const Duration(days: 3)),
  location: 'Hall B',
  description: Value(description),
);

class _FakePicker implements PhotoPicker {
  _FakePicker(this.result);
  Object? result; // Uint8List, null (cancel) or an exception
  int calls = 0;

  @override
  Future<Uint8List?> pick({int maxSide = 1600}) async {
    calls++;
    if (result is Exception) throw result! as Exception;
    return result as Uint8List?;
  }
}

void main() {
  group('database', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    test(
      'set, replace and remove a poster; deleting the event drops it',
      () async {
        final id = await db.addEvent(seminar());
        expect(await db.watchPoster(id).first, isNull);
        await db.setPoster(id, Uint8List.fromList([1, 2, 3]));
        await db.setPoster(id, Uint8List.fromList([4, 5]));
        expect(await db.watchPoster(id).first, [4, 5]);
        await db.setPoster(id, null);
        expect(await db.watchPoster(id).first, isNull);

        await db.setPoster(id, png);
        await db.deleteEvent(id);
        expect(await db.select(db.eventPosters).get(), isEmpty);
      },
    );

    test('search finds an event by its description', () async {
      await db.addEvent(seminar(description: 'Talk on graph neural nets'));
      final events = await db.watchEvents().first;
      final results = search(
        'graph neural',
        SearchSource(events: events),
        S.forLanguage('en'),
      );
      expect(results.single.kind, SearchKind.event);
    });
  });

  test('a v4 database upgrades to v5 and keeps its events', () async {
    final dir = Directory.systemTemp.createTempSync('campuslife_v5');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/db.sqlite');
    var db = AppDatabase(NativeDatabase(file));
    await db.addEvent(seminar());
    await downgradeToV4(db);
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final event = (await db.watchEvents().first).single;
    expect(event.title, 'AI seminar');
    expect(event.description, isNull);
    await db.setPoster(event.id, png);
    expect(await db.watchPoster(event.id).first, png);
  });

  test('backup carries the description and the poster', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final withPoster = await db.addEvent(seminar(description: 'Free pizza'));
    await db.setPoster(withPoster, png);
    await db.addEvent(seminar()); // no poster

    final json = await Backup.exportJson(db);
    final other = AppDatabase(NativeDatabase.memory());
    addTearDown(other.close);
    await Backup.restore(other, Backup.parse(json));

    final events = await other.watchEvents().first;
    expect(events.map((e) => e.description), contains('Free pizza'));
    final posters = await other.select(other.eventPosters).get();
    expect(posters.single.image, png);
    expect(
      posters.single.eventId,
      events.firstWhere((e) => e.description == 'Free pizza').id,
    );

    // A damaged poster is reported, not restored half-way.
    final broken = (jsonDecode(json) as Map<String, Object?>);
    ((broken['events']! as List).first as Map)['poster'] = '%%%';
    expect(
      () => Backup.parse(jsonEncode(broken)),
      throwsA(isA<BackupFormatException>()),
    );
  });

  group('screens', () {
    late AppDatabase db;
    late _FakePicker picker;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      picker = _FakePicker(png);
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

    Future<void> pump(WidgetTester tester, {String lang = 'en'}) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            photoPickerProvider.overrideWithValue(picker),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: Locale(lang),
            supportedLocales: const [Locale('fa'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const EventsScreen(),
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

    Finder field(String label) => find.widgetWithText(TextFormField, label);

    Future<void> scrollTo(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
    }

    testWidgets('add an event with a description and a poster', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Add event'));
      await settle(tester);
      await tester.enterText(field('Event title'), 'AI seminar');
      await tester.enterText(field('Location or link'), 'Hall B');
      await scrollTo(tester, field('Description (Optional)'));
      await tester.enterText(
        field('Description (Optional)'),
        'Talk on graph neural nets',
      );
      await scrollTo(tester, find.text('Add poster'));
      await tester.tap(find.text('Add poster'));
      await settle(tester);
      expect(picker.calls, 1);
      expect(find.byType(PosterImage), findsOneWidget);
      expect(find.text('Remove poster'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await settle(tester);

      final saved = await tester.runAsync(() => db.select(db.events).get());
      expect(saved!.single.description, 'Talk on graph neural nets');
      final poster = await tester.runAsync(
        () => db.select(db.eventPosters).get(),
      );
      expect(poster!.single.image, png);

      // The list shows the poster thumbnail and the description.
      expect(find.byType(PosterImage), findsOneWidget);
      expect(find.text('Talk on graph neural nets'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('remove the poster of an existing event', (tester) async {
      await tester.runAsync(() async {
        final id = await db.addEvent(seminar());
        await db.setPoster(id, png);
      });
      await pump(tester, lang: 'fa');
      expect(find.byType(PosterImage), findsOneWidget);
      await tester.tap(find.text('AI seminar'));
      await settle(tester);
      final remove = find.text('حذف پوستر');
      await scrollTo(tester, remove);
      await tester.tap(remove);
      await settle(tester);
      expect(find.text('افزودن پوستر'), findsOneWidget);
      await tester.tap(find.text('ذخیره'));
      await settle(tester);

      final posters = await tester.runAsync(
        () => db.select(db.eventPosters).get(),
      );
      expect(posters, isEmpty);
      expect(find.byType(PosterImage), findsNothing);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('an unreadable image shows a message, cancel does nothing', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text('Add event'));
      await settle(tester);
      final add = find.text('Add poster');
      await scrollTo(tester, add);

      picker.result = null; // cancelled
      await tester.tap(add);
      await settle(tester);
      expect(find.byType(PosterImage), findsNothing);

      picker.result = PlatformException(code: 'decode');
      await tester.tap(add);
      await settle(tester);
      expect(find.text("Couldn't read that image"), findsOneWidget);
      expect(find.byType(PosterImage), findsNothing);
      await unmount(tester);
    });
  });
}
