import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/core/utils/month_grid.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/domain/agenda.dart';
import 'package:campus_life/providers.dart';
import 'package:campus_life/ui/screens/calendar/calendar_screen.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MonthGrid', () {
    test('Aban 1405: 30 days, starts Friday 23 Oct 2026', () {
      final g = MonthGrid.of(DateTime(2026, 11, 10), jalali: true);
      expect(g.title, 'آبان ۱۴۰۵');
      expect(g.days, hasLength(30));
      expect(g.days.first, DateTime(2026, 10, 23));
      expect(g.leadingBlanks(), 6); // Sat-first grid; Friday is the 7th column
      expect(g.dayLabel(DateTime(2026, 11, 10)), '۱۹');
    });

    test('Jalali navigation, including the year boundary', () {
      final aban = MonthGrid.of(DateTime(2026, 11, 10), jalali: true);
      expect(aban.shift(1).days.first, DateTime(2026, 11, 22)); // 1 Azar
      final esfand = MonthGrid.of(DateTime(2027, 3, 1), jalali: true);
      expect(esfand.title, contains('اسفند'));
      expect(esfand.shift(1).title, 'فروردین ۱۴۰۶');
    });

    test('Gregorian grid and navigation across a year', () {
      final nov = MonthGrid.of(DateTime(2026, 11, 16), jalali: false);
      expect(nov.title, 'November 2026');
      expect(nov.days, hasLength(30));
      expect(nov.leadingBlanks(), 1); // 1 Nov 2026 is a Sunday
      expect(nov.shift(2).title, 'January 2027');
      expect(nov.shift(-11).title, 'December 2025');
    });

    test('weekOf returns Saturday → Friday', () {
      final week = MonthGrid.weekOf(DateTime(2026, 11, 16)); // Monday
      expect(week.first, DateTime(2026, 11, 14));
      expect(week.last, DateTime(2026, 11, 20));
    });
  });

  group('agenda', () {
    final semester = Semester(
      id: 1,
      title: 'Fall',
      startDate: DateTime(2026, 9, 1),
      endDate: DateTime(2027, 1, 20),
      isArchived: false,
      totalCredits: 3,
      createdAt: DateTime(2026, 9, 1),
    );
    Course course(int id) => Course(
      id: id,
      semesterId: 1,
      title: 'Course $id',
      code: 'C$id',
      instructor: 'Dr',
      credits: 3,
      colorHex: '#2563EB',
      createdAt: DateTime(2026, 9, 1),
    );
    final ds = course(1), os = course(2);
    final monday = DateTime(2026, 11, 16);

    final src = AgendaSource(
      semester: semester,
      sessions: [
        (
          session: const TimetableSession(
            id: 1,
            courseId: 1,
            dayOfWeek: 3, // Monday
            startTime: '08:00',
            endTime: '10:00',
            classroom: '102',
            repeatWeekly: true,
          ),
          course: ds,
        ),
      ],
      assignments: [
        AssignmentView(
          assignment: Assignment(
            id: 7,
            courseId: 2,
            title: 'HW',
            // Original deadline Saturday, extended to Monday 23:59.
            originalDeadline: DateTime(2026, 11, 14, 23, 59),
            extendedDeadline: DateTime(2026, 11, 16, 23, 59),
            isCompleted: false,
            createdAt: DateTime(2026, 11, 1),
          ),
          course: os,
          checklistTotal: 0,
          checklistDone: 0,
        ),
      ],
      events: [
        Event(
          id: 3,
          title: 'Seminar',
          category: 'seminar',
          eventDate: DateTime(2026, 11, 16, 14),
          location: 'Hall',
          hasReminder: false,
        ),
      ],
    );

    test('a day lists class, event and deadline in time order', () {
      final items = agendaForDay(monday, src, now: DateTime(2026, 11, 15));
      expect(items.map((i) => i.kind), [
        AgendaKind.classSession,
        AgendaKind.event,
        AgendaKind.assignment,
      ]);
      expect(items.first.time, DateTime(2026, 11, 16, 8));
    });

    test(
      'extended assignments appear on the extended date, not the original',
      () {
        expect(
          agendaForDay(
            DateTime(2026, 11, 14),
            src,
          ).where((i) => i.kind == AgendaKind.assignment),
          isEmpty,
        );
      },
    );

    test('classes only repeat inside the semester', () {
      final afterSemester = DateTime(2027, 1, 25); // a Monday
      expect(agendaForDay(afterSemester, src), isEmpty);
    });

    test('filters by kind and by course (course filter hides events)', () {
      final onlyEvents = agendaForDay(
        monday,
        src,
        filter: const AgendaFilter(kinds: {AgendaKind.event}),
      );
      expect(onlyEvents.single.title, 'Seminar');

      final onlyCourse2 = agendaForDay(
        monday,
        src,
        filter: const AgendaFilter(courseId: 2),
      );
      expect(onlyCourse2.single.kind, AgendaKind.assignment);
    });

    test('markers skip weekly classes', () {
      final m = markersFor([monday, DateTime(2026, 11, 17)], src);
      expect(m[monday], {AgendaKind.assignment, AgendaKind.event});
      expect(m[DateTime(2026, 11, 17)], isNull);
    });
  });

  group('CalendarScreen', () {
    late AppDatabase db;
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      final sem = await db.startNewSemester(
        title: 'Fall',
        start: day.subtract(const Duration(days: 30)),
        end: day.add(const Duration(days: 60)),
      );
      final c = await db.addCourse(
        CoursesCompanion.insert(
          semesterId: sem,
          title: 'Data Structures',
          code: 'CE204',
          instructor: 'Dr. M',
          colorHex: '#2563EB',
          createdAt: day,
        ),
      );
      // A class on today's weekday, an event and a deadline today.
      await db.addSession(
        TimetableSessionsCompanion.insert(
          courseId: c,
          dayOfWeek: ((day.weekday + 1) % 7) + 1,
          startTime: '08:00',
          endTime: '10:00',
          classroom: '102',
        ),
      );
      await db.addEvent(
        EventsCompanion.insert(
          title: 'AI Seminar',
          category: 'seminar',
          eventDate: day.add(const Duration(hours: 18)),
          location: 'Main hall',
          hasReminder: const Value(true),
        ),
      );
      await db.addAssignment(
        AssignmentsCompanion.insert(
          courseId: c,
          title: 'HW3',
          originalDeadline: day.add(const Duration(hours: 23, minutes: 59)),
          createdAt: day,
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
        testWidgets('today shows class, event and deadline ($lang, $phone)', (
          tester,
        ) async {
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
                home: const CalendarScreen(),
              ),
            ),
          );
          await settle(tester);
          expect(tester.takeException(), isNull);

          // Scroll like a user would: items below the fold aren't built yet.
          final list = find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          );
          Future<void> see(String text) => tester.scrollUntilVisible(
            find.text(text),
            100,
            scrollable: list.first,
          );

          // "Data Structures" is the class and the deadline's subtitle.
          expect(find.text('Data Structures'), findsWidgets);
          await see('AI Seminar');
          await see('HW3');

          // Turning off the "Event" filter hides the seminar.
          final eventChip = find.widgetWithText(
            FilterChip,
            en ? 'Event' : 'رویداد',
          );
          await tester.ensureVisible(eventChip);
          await tester.tap(eventChip);
          await settle(tester);
          expect(find.text('AI Seminar'), findsNothing);
          await see('HW3');

          // Week view still shows today's agenda and fits.
          // Scroll back up to the toggle (it must be fully on screen).
          final week = find.text(en ? 'Week' : 'هفتگی');
          await tester.drag(list.first, const Offset(0, 2000));
          await settle(tester);
          await tester.tap(week);
          await settle(tester);
          final toggle = tester.widget<SegmentedButton<bool>>(
            find.byType(SegmentedButton<bool>),
          );
          expect(toggle.selected, {true}); // week mode is really on
          expect(find.text('Data Structures'), findsWidgets);
          expect(tester.takeException(), isNull);

          // Add-event sheet opens without layout errors.
          await tester.tap(find.text(en ? 'Add event' : 'افزودن رویداد'));
          await settle(tester);
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
        });
      }
    }
  });
}
