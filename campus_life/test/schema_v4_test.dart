import 'dart:convert';
import 'dart:io';

import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/data/backup.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/domain/reminders.dart';
import 'package:campus_life/providers.dart';
import 'package:campus_life/ui/screens/course_details/course_details_screen.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/old_schema.dart';

/// A semester with one course and one assignment; returns their ids.
Future<({int course, int assignment})> seed(AppDatabase db) async {
  final semester = await db.startNewSemester(
    title: 'Fall',
    start: DateTime(2026, 9, 1),
    end: DateTime(2027, 1, 20),
  );
  final course = await db.addCourse(
    CoursesCompanion.insert(
      semesterId: semester,
      title: 'Algorithms',
      code: 'CE204',
      instructor: 'Dr. X',
      colorHex: '#2563EB',
      createdAt: DateTime(2026, 9, 1),
    ),
  );
  final assignment = await db.addAssignment(
    AssignmentsCompanion.insert(
      courseId: course,
      title: 'HW3',
      originalDeadline: DateTime(2026, 11, 10, 23, 59),
      createdAt: DateTime(2026, 10, 1),
    ),
  );
  return (course: course, assignment: assignment);
}

void main() {
  group('extension history (§9.2)', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    test('every extension is kept; the original never changes', () async {
      final ids = await seed(db);
      await db.extendDeadline(
        ids.assignment,
        DateTime(2026, 11, 13, 23, 59),
        'Holiday',
        now: DateTime(2026, 11, 9),
      );
      await db.extendDeadline(
        ids.assignment,
        DateTime(2026, 11, 20, 23, 59),
        null,
        now: DateTime(2026, 11, 12),
      );

      final a = await (db.select(
        db.assignments,
      )..where((a) => a.id.equals(ids.assignment))).getSingle();
      expect(a.originalDeadline, DateTime(2026, 11, 10, 23, 59));
      expect(a.extendedDeadline, DateTime(2026, 11, 20, 23, 59)); // latest
      expect(a.extensionReason, isNull);

      final history = await db.watchExtensions(ids.assignment).first;
      expect(
        [
          for (final e in history)
            (e.previousDeadline.day, e.newDeadline.day, e.reason),
        ],
        [(10, 13, 'Holiday'), (13, 20, null)],
      );

      // Deleting the assignment takes its history with it.
      await db.deleteAssignment(ids.assignment);
      expect(await db.select(db.deadlineExtensions).get(), isEmpty);
    });
  });

  test('a v3 database upgrades to v4, keeping its extension', () async {
    final dir = Directory.systemTemp.createTempSync('campuslife_v4');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/db.sqlite');

    var db = AppDatabase(NativeDatabase(file));
    final ids = await seed(db);
    await db.extendDeadline(
      ids.assignment,
      DateTime(2026, 11, 13, 23, 59),
      'Holiday',
    );
    await downgradeToV3(db); // drops the history table and new columns
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final history = await db.watchExtensions(ids.assignment).first;
    expect(history, hasLength(1));
    expect(history.single.previousDeadline, DateTime(2026, 11, 10, 23, 59));
    expect(history.single.newDeadline, DateTime(2026, 11, 13, 23, 59));
    expect(history.single.reason, 'Holiday');

    // The new columns work.
    await db.addExam(
      ExamsCompanion.insert(
        courseId: ids.course,
        examType: 'quiz',
        examDate: DateTime(2026, 11, 20, 9),
        classroom: 'A',
        title: const Value('Quiz 2'),
        description: const Value('Open book'),
      ),
    );
    final exam = await db.select(db.exams).getSingle();
    expect((exam.title, exam.description), ('Quiz 2', 'Open book'));
  });

  group('backup carries the v4 fields', () {
    test(
      'round trip: history, exam title/description, phase description',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final ids = await seed(db);
        await db.extendDeadline(ids.assignment, DateTime(2026, 11, 13), 'A');
        await db.extendDeadline(ids.assignment, DateTime(2026, 11, 15), 'B');
        await db.addExam(
          ExamsCompanion.insert(
            courseId: ids.course,
            examType: 'quiz',
            examDate: DateTime(2026, 11, 20, 9),
            classroom: 'A',
            title: const Value('Quiz 2'),
            description: const Value('Open book'),
          ),
        );
        final project = await db.addProject(courseId: ids.course, title: 'P');
        await db.addPhase(
          projectId: project,
          title: 'Lexer',
          deadline: DateTime(2026, 12, 1),
          description: 'Tokens and errors',
        );

        final json = jsonEncode(await Backup.export(db));
        final other = AppDatabase(NativeDatabase.memory());
        addTearDown(other.close);
        await Backup.restore(other, Backup.parse(json));

        final exam = await other.select(other.exams).getSingle();
        expect((exam.title, exam.description), ('Quiz 2', 'Open book'));
        final phase = await other.select(other.projectPhases).getSingle();
        expect(phase.description, 'Tokens and errors');
        final a = await other.select(other.assignments).getSingle();
        final history = await other.watchExtensions(a.id).first;
        expect([for (final e in history) e.reason], ['A', 'B']);
        expect(history.last.previousDeadline, DateTime(2026, 11, 13));
      },
    );

    test(
      'an older backup (latest extension only) gets one history entry',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final original = DateTime(2026, 11, 10).millisecondsSinceEpoch;
        final extended = DateTime(2026, 11, 13).millisecondsSinceEpoch;
        final data = Backup.parse(
          jsonEncode({
            'app': 'CampusLife',
            'semesters': [
              {
                'title': 'Fall',
                'startDate': 0,
                'endDate': 1,
                'courses': [
                  {
                    'title': 'Algorithms',
                    'assignments': [
                      {
                        'title': 'HW3',
                        'originalDeadline': original,
                        'extendedDeadline': extended,
                        'extensionReason': 'Holiday',
                      },
                    ],
                  },
                ],
              },
            ],
          }),
        );
        await Backup.restore(db, data);
        final a = await db.select(db.assignments).getSingle();
        final history = await db.watchExtensions(a.id).first;
        expect(history.single.reason, 'Holiday');
        expect(
          history.single.previousDeadline.millisecondsSinceEpoch,
          original,
        );
        expect(history.single.newDeadline.millisecondsSinceEpoch, extended);
      },
    );
  });

  group('course details UI', () {
    late AppDatabase db;
    late ({int course, int assignment}) ids;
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

    Future<void> pump(
      WidgetTester tester,
      int tab, {
      String lang = 'en',
      Future<void> Function()? extra,
    }) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      ids = (await tester.runAsync(() => seed(db)))!;
      // Data goes in before the screen is up: drift writes inside runAsync
      // can deadlock once the screen's live queries exist.
      if (extra != null) await tester.runAsync(extra);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: Locale(lang),
            supportedLocales: const [Locale('fa'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: CourseDetailsScreen(courseId: ids.course, initialTab: tab),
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

    testWidgets('extend twice, then read the history', (tester) async {
      await pump(tester, CourseTab.assignments);
      expect(find.textContaining('Extension history'), findsNothing);

      for (final reason in ['Holiday', 'Server down']) {
        await tester.tap(find.text('Extend deadline'));
        await settle(tester);
        // A fresh entry each time: the reason starts empty.
        final field = find.widgetWithText(TextField, 'Reason (Optional)');
        expect(tester.widget<TextField>(field).controller!.text, isEmpty);
        await tester.enterText(field, reason);
        await tester.tap(find.text('Save extension'));
        await settle(tester);
      }

      await tester.tap(find.text('Extension history (2)'));
      await settle(tester);
      expect(find.text('Deadline extension history'), findsOneWidget);
      expect(find.text('Holiday'), findsOneWidget);
      expect(find.text('Server down'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('exam title and description: form and card', (tester) async {
      await pump(tester, CourseTab.exams);
      await tester.tap(find.text('Add exam'));
      await settle(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title (Optional)'),
        'Quiz 2',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Location (Optional)'),
        'Hall A',
      );
      final desc = find.widgetWithText(TextFormField, 'Description (Optional)');
      await tester.ensureVisible(desc);
      await tester.pumpAndSettle();
      await tester.enterText(desc, 'Open book, bring a calculator');
      await tester.tap(find.text('Save'));
      await settle(tester);

      expect(find.text('Quiz 2'), findsOneWidget);
      expect(find.text('Open book, bring a calculator'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('phase description shows in the phase', (tester) async {
      await pump(
        tester,
        CourseTab.projects,
        lang: 'fa',
        extra: () async {
          final course = (await db.select(db.courses).getSingle()).id;
          final p = await db.addProject(courseId: course, title: 'Compiler');
          await db.addPhase(
            projectId: p,
            title: 'Lexer',
            deadline: DateTime.now().add(const Duration(days: 5)),
            description: 'توکن‌ها و پیام‌های خطا',
          );
        },
      );
      // The current phase starts expanded.
      expect(find.text('توکن‌ها و پیام‌های خطا'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });
  });
}
