import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/domain/timetable.dart';
import 'package:campus_life/providers.dart';
import 'package:campus_life/ui/screens/timetable/timetable_screen.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Slot slot(int id, int day, String start, String end) =>
    (id: id, day: day, start: start, end: end);

void main() {
  group('timetable rules', () {
    test('time conversion round-trips and zero-pads', () {
      expect(toMinutes('08:30'), 510);
      expect(fromMinutes(510), '08:30');
      expect(fromMinutes(toMinutes('13:05')), '13:05');
    });

    test('overlap on the same day only; back-to-back is not a clash', () {
      final a = slot(1, 1, '08:00', '10:00');
      expect(overlaps(a, slot(2, 1, '09:30', '11:00')), isTrue);
      expect(overlaps(a, slot(3, 1, '10:00', '12:00')), isFalse);
      expect(overlaps(a, slot(4, 2, '08:00', '10:00')), isFalse);
      expect(overlaps(a, slot(5, 1, '08:30', '09:00')), isTrue); // inside
    });

    test('clashingIds marks both sides of every clash', () {
      final ids = clashingIds([
        slot(1, 1, '08:00', '10:00'),
        slot(2, 1, '09:00', '11:00'),
        slot(3, 1, '13:00', '15:00'),
        slot(4, 3, '08:00', '10:00'),
      ]);
      expect(ids, {1, 2});
    });

    test('clashesWith ignores the session itself (editing)', () {
      final a = slot(1, 1, '08:00', '10:00');
      expect(
        clashesWith(a, [a, slot(2, 1, '09:00', '09:30')]).map((s) => s.id),
        [2],
      );
    });

    test('isOngoing', () {
      final a = slot(1, 1, '08:00', '10:00');
      expect(isOngoing(a, toMinutes('08:00')), isTrue);
      expect(isOngoing(a, toMinutes('09:59')), isTrue);
      expect(isOngoing(a, toMinutes('10:00')), isFalse);
    });
  });

  group('TimetableScreen', () {
    late AppDatabase db;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      final sem = await db.startNewSemester(
        title: 'Fall 1405',
        start: DateTime(2026, 9, 1),
        end: DateTime(2027, 1, 1),
      );
      Future<int> course(String title, String color) => db.addCourse(
        CoursesCompanion.insert(
          semesterId: sem,
          title: title,
          code: 'C',
          instructor: 'Dr. X',
          colorHex: color,
          defaultRoom: const Value('Room 102'),
          createdAt: DateTime(2026, 9, 1),
        ),
      );
      final ds = await course('Data Structures', '#2563EB');
      final os = await course('Operating Systems', '#0D9488');
      Future<void> session(int c, int day, String a, String b) => db.addSession(
        TimetableSessionsCompanion.insert(
          courseId: c,
          dayOfWeek: day,
          startTime: a,
          endTime: b,
          classroom: 'Room 102',
        ),
      );
      await session(ds, 1, '08:00', '10:00'); // Saturday
      await session(os, 1, '09:00', '11:00'); // Saturday — clashes
      await session(os, 3, '13:30', '15:30'); // Monday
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

    Future<void> pump(
      WidgetTester tester,
      String lang,
      Size size,
      double dpr,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: Locale(lang),
            supportedLocales: const [Locale('fa'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const TimetableScreen(),
          ),
        ),
      );
      await settle(tester);
    }

    /// Unmount (cancels the clock timer and drift streams) and flush timers.
    Future<void> finish(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }

    const phones = {
      '411dp': (Size(1080, 2400), 2.625),
      '360dp': (Size(1080, 2280), 3.0),
    };

    for (final MapEntry(key: phone, value: (size, dpr)) in phones.entries) {
      for (final lang in ['en', 'fa']) {
        testWidgets('Saturday shows both sessions with clash badges '
            '($lang, $phone)', (tester) async {
          await pump(tester, lang, size, dpr);
          final en = lang == 'en';

          await tester.tap(find.text(en ? 'Sat' : 'شنبه').first);
          await settle(tester);
          expect(find.text('Data Structures'), findsOneWidget);
          expect(find.text('Operating Systems'), findsOneWidget);
          expect(find.text(en ? 'Clash' : 'تداخل'), findsNWidgets(2));

          // Add-session sheet: fits, and warns about the 08:00–10:00 clash.
          await tester.tap(find.text(en ? 'Add session' : 'افزودن جلسه'));
          await settle(tester);
          expect(tester.takeException(), isNull);
          await tester.tap(find.byType(DropdownButtonFormField<int>));
          await settle(tester);
          await tester.tap(find.text('Operating Systems').last);
          await settle(tester);
          expect(
            find.textContaining(en ? 'Clashes with' : 'تداخل با'),
            findsWidgets,
          );
          expect(
            find.text(en ? 'Save anyway' : 'ذخیره با وجود تداخل'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          await finish(tester);
        });
      }
    }

    testWidgets('tapping a far day slides one page, without passing through '
        'the days in between', (tester) async {
      await pump(tester, 'en', const Size(1080, 2400), 2.625);
      final primary = AppTheme.light().colorScheme.primary;
      bool isSelected(String day) =>
          tester
              .widget<Material>(
                find
                    .ancestor(
                      of: find.text(day),
                      matching: find.byType(Material),
                    )
                    .first,
              )
              .color ==
          primary;

      await tester.tap(find.text('Sat'));
      await settle(tester);
      expect(find.text('Data Structures'), findsOneWidget);

      // Saturday → Friday (6 days away).
      await tester.tap(find.text('Fri'));
      await tester.pump(); // start
      await tester.pump(const Duration(milliseconds: 100)); // mid-slide
      // The highlight went straight to Friday…
      expect(isSelected('Fri'), isTrue);
      for (final d in ['Sat', 'Sun', 'Mon', 'Tue', 'Wed', 'Thu']) {
        expect(isSelected(d), isFalse, reason: d);
      }
      // …and the slide comes from Thursday, not from Saturday's page.
      expect(find.text('Data Structures'), findsNothing);

      await tester.pumpAndSettle();
      expect(find.text('No classes on this day'), findsOneWidget);
      expect(isSelected('Fri'), isTrue);

      // Going back (Friday → Monday) works the same in the other direction.
      await tester.tap(find.text('Mon'));
      await tester.pumpAndSettle();
      expect(isSelected('Mon'), isTrue);
      expect(find.text('Operating Systems'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('tapping a session opens the edit sheet; delete removes it', (
      tester,
    ) async {
      await pump(tester, 'en', const Size(1080, 2400), 2.625);
      await tester.tap(find.text('Mon'));
      await settle(tester);
      expect(find.text('Operating Systems'), findsOneWidget);

      await tester.tap(find.text('Operating Systems'));
      await settle(tester);
      expect(find.text('Edit session'), findsWidgets);

      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await settle(tester);
      expect(find.text('No classes on this day'), findsOneWidget);
      await finish(tester);
    });
  });
}
