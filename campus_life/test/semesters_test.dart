import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/core/utils/numbers.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/providers.dart';
import 'package:campus_life/ui/screens/semesters/semesters_screen.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GPA input', () {
    test('accepts Persian digits and decimal separators', () {
      expect(normalizeDigits('۱۸٫۴۵'), '18.45');
      expect((parseGpa('۱۸٫۴۵') as GpaValue).value, 18.45);
      expect((parseGpa('17,5') as GpaValue).value, 17.5);
      expect((parseGpa(' 20 ') as GpaValue).value, 20);
    });

    test('empty and invalid input', () {
      expect(parseGpa('   '), isA<GpaEmpty>());
      expect(parseGpa('21'), isA<GpaInvalid>());
      expect(parseGpa('-1'), isA<GpaInvalid>());
      expect(parseGpa('abc'), isA<GpaInvalid>());
    });
  });

  group('semester data', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<int> course(int sem) => db.addCourse(
      CoursesCompanion.insert(
        semesterId: sem,
        title: 'C',
        code: 'C1',
        instructor: 'Dr',
        colorHex: '#2563EB',
        createdAt: DateTime(2026, 9, 1),
      ),
    );

    test('archiving without a GPA keeps one entered earlier', () async {
      final id = await db.startNewSemester(
        title: 'Fall',
        start: DateTime(2026, 9, 1),
        end: DateTime(2027, 1, 1),
      );
      final sem = (await db.watchActiveSemester().first)!;
      await db.updateSemester(sem.copyWith(gpa: const Value(18.2)));
      await db.archiveSemester(id);
      final archived = (await db.watchArchivedSemesters().first).single;
      expect(archived.gpa, 18.2);
      expect(await db.watchActiveSemester().first, isNull);
    });

    test('course counts per semester, and deleting cascades', () async {
      final a = await db.startNewSemester(
        title: 'A',
        start: DateTime(2026, 2, 1),
        end: DateTime(2026, 6, 1),
      );
      await course(a);
      await course(a);
      final b = await db.startNewSemester(
        title: 'B',
        start: DateTime(2026, 9, 1),
        end: DateTime(2027, 1, 1),
      );
      final c = await course(b);
      await db.addAssignment(
        AssignmentsCompanion.insert(
          courseId: c,
          title: 'HW',
          originalDeadline: DateTime(2026, 11, 1),
          createdAt: DateTime(2026, 10, 1),
        ),
      );

      expect(await db.watchCourseCounts().first, {a: 2, b: 1});
      await db.deleteSemester(b);
      expect(await db.watchCourseCounts().first, {a: 2});
      expect(await db.select(db.assignments).get(), isEmpty);
    });
  });

  group('SemestersScreen', () {
    late AppDatabase db;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      final old = await db.startNewSemester(
        title: 'Spring 1405',
        start: DateTime(2026, 2, 1),
        end: DateTime(2026, 6, 20),
      );
      await db.archiveSemester(old, gpa: 17.9);
      final fall = await db.startNewSemester(
        title: 'Fall 1405',
        start: DateTime(2026, 9, 23),
        end: DateTime(2027, 1, 20),
      );
      await db.addCourse(
        CoursesCompanion.insert(
          semesterId: fall,
          title: 'Data Structures',
          code: 'CE204',
          instructor: 'Dr. M',
          colorHex: '#2563EB',
          createdAt: DateTime(2026, 9, 23),
        ),
      );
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

    const phones = {
      '411dp': (Size(1080, 2400), 2.625),
      '360dp': (Size(1080, 2280), 3.0),
    };

    for (final MapEntry(key: phone, value: (size, dpr)) in phones.entries) {
      for (final lang in ['en', 'fa']) {
        testWidgets('end the semester with a GPA and start a new one '
            '($lang, $phone)', (tester) async {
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
                home: const SemestersScreen(),
              ),
            ),
          );
          await settle(tester);
          expect(tester.takeException(), isNull);
          expect(find.text('Fall 1405'), findsOneWidget);
          expect(find.text('Spring 1405'), findsOneWidget);
          expect(
            find.textContaining(en ? 'GPA 17.90' : 'معدل ۱۷.۹۰'),
            findsOneWidget,
          );

          // End semester → dialog; an out-of-range GPA is rejected.
          await tester.tap(find.text(en ? 'End semester' : 'اتمام نیم‌سال'));
          await settle(tester);
          expect(tester.takeException(), isNull);
          final archive = find.text(en ? 'Archive & start' : 'آرشیو و شروع');
          await tester.enterText(find.byType(TextFormField), '25');
          await tester.tap(archive);
          await settle(tester);
          expect(
            find.text(
              en
                  ? 'GPA must be a number from 0 to 20'
                  : 'معدل باید عددی بین ۰ تا ۲۰ باشد',
            ),
            findsOneWidget,
          );

          // A Persian-typed GPA works; then the new-semester sheet opens.
          await tester.enterText(find.byType(TextFormField), '۱۸٫۵');
          await tester.tap(archive);
          await settle(tester);
          await tester.enterText(
            find.byType(TextFormField).first,
            'Winter 1405',
          );
          await tester.tap(find.text(en ? 'Save' : 'ذخیره'));
          await settle(tester);

          expect(find.text('Winter 1405'), findsOneWidget); // new current term
          expect(
            find.textContaining(en ? 'GPA 18.50' : 'معدل ۱۸.۵۰'),
            findsOneWidget,
          ); // Fall, archived with its GPA
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
        });
      }
    }

    testWidgets('an archived semester shows its courses and can be deleted', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      // Archive Fall so it has a course in the archive.
      await tester.runAsync(() async {
        final fall = (await db.watchActiveSemester().first)!;
        await db.archiveSemester(fall.id, gpa: 18);
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('en'),
            supportedLocales: const [Locale('fa'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const SemestersScreen(),
          ),
        ),
      );
      await settle(tester);
      expect(find.text('No active semester'), findsOneWidget);

      await tester.tap(find.text('Fall 1405'));
      await settle(tester);
      expect(find.textContaining('Data Structures'), findsOneWidget);
      expect(find.text('GPA 18.00'), findsOneWidget);

      await tester.tap(find.byType(PopupMenuButton<String>));
      await settle(tester);
      await tester.tap(find.text('Delete semester'));
      await settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await settle(tester);
      expect(find.text('Fall 1405'), findsNothing);
      expect(find.text('Spring 1405'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
