import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/providers.dart';
import 'package:campus_life/ui/screens/timetable/session_form_sheet.dart';
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Adding a class on several days at once: one session per day, same time.
void main() {
  late AppDatabase db;
  late int algorithms;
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

  /// One course. [existing] adds another course's class on Monday 8–10;
  /// [editing] gives Algorithms a Saturday class and opens it for editing.
  Future<void> pump(
    WidgetTester tester, {
    bool existing = false,
    bool editing = false,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final initial = await tester.runAsync(() async {
      final semester = await db.startNewSemester(
        title: 'Fall',
        start: DateTime(2026, 9, 1),
        end: DateTime(2027, 1, 20),
      );
      Future<int> course(String title) => db.addCourse(
        CoursesCompanion.insert(
          semesterId: semester,
          title: title,
          code: '',
          instructor: '',
          colorHex: '#2563EB',
          createdAt: DateTime(2026, 9, 1),
        ),
      );
      algorithms = await course('Algorithms');
      if (existing) {
        await db.addSession(
          TimetableSessionsCompanion.insert(
            courseId: await course('Databases'),
            dayOfWeek: 3, // Monday
            startTime: '08:00',
            endTime: '10:00',
            classroom: 'Room 7',
          ),
        );
      }
      if (!editing) return null;
      final id = await db.addSession(
        TimetableSessionsCompanion.insert(
          courseId: algorithms,
          dayOfWeek: 1,
          startTime: '08:00',
          endTime: '10:00',
          classroom: '',
        ),
      );
      return (db.select(
        db.timetableSessions,
      )..where((t) => t.id.equals(id))).getSingle();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('en'),
          supportedLocales: const [Locale('fa'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: SessionFormSheet(initial: initial, initialDay: 1),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> pickCourse(WidgetTester tester) async {
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await settle(tester);
    await tester.tap(find.text('Algorithms').last);
    await settle(tester);
  }

  Future<List<TimetableSession>> saved(WidgetTester tester) async =>
      (await tester.runAsync(
        () =>
            (db.select(db.timetableSessions)
                  ..where((t) => t.courseId.equals(algorithms))
                  ..orderBy([(t) => OrderingTerm.asc(t.dayOfWeek)]))
                .get(),
      ))!;

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('Saturday and Monday at the same time → two classes', (
    tester,
  ) async {
    await pump(tester);
    expect(find.textContaining('pick one or more'), findsOneWidget);
    await pickCourse(tester);
    await tester.tap(find.text('Mon')); // Saturday is already chosen
    await tester.pump();
    await tester.tap(find.text('Save'));
    await settle(tester);

    final rows = await saved(tester);
    expect([for (final r in rows) r.dayOfWeek], [1, 3]); // Sat, Mon
    expect(rows.map((r) => (r.startTime, r.endTime)).toSet(), {
      ('08:00', '10:00'),
    });
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('days toggle off, but at least one stays chosen', (tester) async {
    await pump(tester);
    await pickCourse(tester);
    await tester.tap(find.text('Mon'));
    await tester.tap(find.text('Sat')); // off: only Monday left
    await tester.tap(find.text('Mon')); // the last one can't be removed
    await tester.pump();
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect([for (final r in await saved(tester)) r.dayOfWeek], [3]);
    await unmount(tester);
  });

  testWidgets('a clash on one of the days names that day', (tester) async {
    await pump(tester, existing: true);
    await pickCourse(tester);
    expect(find.textContaining('Databases'), findsNothing); // Saturday only
    await tester.tap(find.text('Mon'));
    await tester.pump();
    expect(find.textContaining('Mon: '), findsOneWidget);
    expect(find.text('Save anyway'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('editing moves the class to one other day', (tester) async {
    await pump(tester, editing: true);
    expect(find.text('Day'), findsOneWidget);
    await tester.tap(find.text('Wed'));
    await tester.pump();
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect([for (final r in await saved(tester)) r.dayOfWeek], [5]); // Wed
    await unmount(tester);
  });
}
