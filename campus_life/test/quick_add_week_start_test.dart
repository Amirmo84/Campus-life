import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/core/utils/dates.dart';
import 'package:campus_life/core/utils/month_grid.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/providers.dart';
import 'package:campus_life/ui/screens/calendar/calendar_screen.dart';
import 'package:campus_life/ui/screens/course_details/assignments_tab.dart';
import 'package:campus_life/ui/screens/course_details/exams_tab.dart';
import 'package:campus_life/ui/screens/dashboard_screen.dart';
import 'package:campus_life/ui/screens/events/event_form_sheet.dart';
import 'package:campus_life/ui/screens/profile_screen.dart';
import 'package:campus_life/ui/screens/timetable/session_form_sheet.dart';
import 'package:campus_life/ui/screens/timetable/timetable_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('week order', () {
    test('rotates the Persian week from the chosen first day', () {
      expect(Dates.weekOrder(1), [1, 2, 3, 4, 5, 6, 7]);
      expect(Dates.weekOrder(2), [2, 3, 4, 5, 6, 7, 1]);
      expect(Dates.weekOrder(3), [3, 4, 5, 6, 7, 1, 2]);
      expect(WeekStart.values.map((w) => w.firstDay), [
        1,
        2,
        3,
      ]); // Sat, Sun, Mon
      expect(WeekStart.parse('mon'), WeekStart.monday);
      expect(WeekStart.parse(null), WeekStart.saturday);
      expect(WeekStart.parse('junk'), WeekStart.saturday);
    });

    test('month grid blanks, week and headers follow the first day', () {
      // 1 Nov 2026 is a Sunday.
      final nov = MonthGrid.of(DateTime(2026, 11, 10), jalali: false);
      expect(nov.leadingBlanks(), 1); // Saturday first (default)
      expect(nov.leadingBlanks(WeekStart.sunday.firstDay), 0);
      expect(nov.leadingBlanks(WeekStart.monday.firstDay), 6);

      // Wednesday 4 Nov 2026.
      final wed = DateTime(2026, 11, 4);
      expect(MonthGrid.weekOf(wed).first, DateTime(2026, 10, 31)); // Sat
      expect(MonthGrid.weekOf(wed, 2).first, DateTime(2026, 11, 1)); // Sun
      expect(MonthGrid.weekOf(wed, 3).first, DateTime(2026, 11, 2)); // Mon
      expect(MonthGrid.weekOf(wed, 3).last, DateTime(2026, 11, 8));
      // A Sunday in a Monday-first week belongs to the week before it.
      expect(
        MonthGrid.weekOf(DateTime(2026, 11, 1), 3).first,
        DateTime(2026, 10, 26),
      );

      expect(MonthGrid.weekdayHeaders(false, 3).first, 'Mo');
      expect(MonthGrid.weekdayHeaders(false, 3).last, 'Su');
      expect(MonthGrid.weekdayHeaders(true, 2).first, 'ی');
    });
  });

  group('screens', () {
    late AppDatabase db;
    late int semesterId;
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

    Future<List<int>> seed(WidgetTester tester, {int courses = 2}) async =>
        (await tester.runAsync(() async {
          semesterId = await db.startNewSemester(
            title: 'Fall',
            start: DateTime(2026, 9, 1),
            end: DateTime(2027, 1, 20),
          );
          return [
            for (var i = 0; i < courses; i++)
              await db.addCourse(
                CoursesCompanion.insert(
                  semesterId: semesterId,
                  title: ['Algorithms', 'Databases', 'Networks'][i],
                  code: 'CE${100 + i}',
                  instructor: 'Dr. X',
                  colorHex: '#2563EB',
                  createdAt: DateTime(2026, 9, 1),
                ),
              ),
          ];
        }))!;

    Future<void> pump(
      WidgetTester tester,
      Widget home, {
      Map<String, String> settings = const {},
    }) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      if (settings.isNotEmpty) {
        await tester.runAsync(() => db.setSettings(settings));
      }
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            initialSettingsProvider.overrideWithValue(settings),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('en'),
            supportedLocales: const [Locale('fa'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: home,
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

    const monday = {SettingKeys.weekStart: 'mon'};

    testWidgets('calendar headers start on the chosen day', (tester) async {
      await seed(tester);
      await pump(tester, const CalendarScreen(), settings: monday);
      final mo = tester.getCenter(find.text('Mo'));
      final su = tester.getCenter(find.text('Su'));
      expect(mo.dx, lessThan(su.dx)); // Monday first, Sunday last (LTR)
      await unmount(tester);
    });

    testWidgets('timetable day chips follow the week start, pages match', (
      tester,
    ) async {
      final ids = await seed(tester);
      await tester.runAsync(
        () => db.addSession(
          TimetableSessionsCompanion.insert(
            courseId: ids.first,
            dayOfWeek: 2, // Sunday
            startTime: '08:00',
            endTime: '10:00',
            classroom: 'Room 7',
          ),
        ),
      );
      await pump(
        tester,
        const TimetableScreen(),
        settings: {SettingKeys.weekStart: 'sun'},
      );
      final chips = [
        for (final d in ['Sun', 'Mon', 'Sat'])
          tester.getCenter(find.text(d)).dx,
      ];
      expect(chips[0], lessThan(chips[1])); // Sunday first…
      expect(chips[1], lessThan(chips[2])); // …Saturday last

      // Tapping Sunday shows Sunday's class (page ↔ day mapping).
      await tester.tap(find.text('Sun'));
      await settle(tester);
      expect(find.textContaining('Room 7'), findsWidgets);
      await tester.tap(find.text('Mon'));
      await settle(tester);
      expect(find.textContaining('Room 7'), findsNothing);
      await unmount(tester);
    });

    testWidgets('Profile saves the week start', (tester) async {
      await pump(tester, const ProfileScreen());
      final mon = find.text('Mon');
      await tester.scrollUntilVisible(mon, 200);
      await tester.tap(mon);
      await settle(tester);
      final saved = await tester.runAsync(db.getAllSettings);
      expect(saved![SettingKeys.weekStart], 'mon');

      // Back to Saturday removes the setting (the default).
      await tester.tap(find.text('Sat'));
      await settle(tester);
      final again = await tester.runAsync(db.getAllSettings);
      expect(again!.containsKey(SettingKeys.weekStart), isFalse);
      await unmount(tester);
    });

    testWidgets('no semester → no quick-add button', (tester) async {
      await pump(tester, DashboardScreen(onOpenTab: (_) {}));
      expect(find.text('Quick add'), findsNothing);
      await unmount(tester);
    });

    testWidgets('quick add an assignment: pick the course first', (
      tester,
    ) async {
      final ids = await seed(tester);
      await pump(tester, DashboardScreen(onOpenTab: (_) {}));
      await tester.tap(find.text('Quick add'));
      await settle(tester);
      await tester.tap(find.text('Add assignment'));
      await settle(tester);
      expect(find.text('Which course?'), findsOneWidget);
      await tester.tap(find.text('Databases'));
      await settle(tester);
      final form = tester.widget<AssignmentFormSheet>(
        find.byType(AssignmentFormSheet),
      );
      expect(form.courseId, ids[1]);
      await unmount(tester);
    });

    testWidgets('with one course the picker is skipped', (tester) async {
      final ids = await seed(tester, courses: 1);
      await pump(tester, DashboardScreen(onOpenTab: (_) {}));
      await tester.tap(find.text('Quick add'));
      await settle(tester);
      await tester.tap(find.text('Add exam'));
      await settle(tester);
      expect(find.text('Which course?'), findsNothing);
      expect(
        tester.widget<ExamFormSheet>(find.byType(ExamFormSheet)).courseId,
        ids.single,
      );
      await unmount(tester);
    });

    testWidgets('without courses only events and courses can be added', (
      tester,
    ) async {
      await seed(tester, courses: 0);
      await pump(tester, DashboardScreen(onOpenTab: (_) {}));
      await tester.tap(find.text('Quick add'));
      await settle(tester);
      expect(find.text('Add a course first'), findsNWidgets(4));
      await tester.tap(find.text('Add assignment')); // disabled: nothing
      await settle(tester);
      expect(find.byType(AssignmentFormSheet), findsNothing);
      await tester.tap(find.text('Add event'));
      await settle(tester);
      expect(find.byType(EventFormSheet), findsOneWidget);
      expect(find.byType(SessionFormSheet), findsNothing);
      await unmount(tester);
    });
  });
}
