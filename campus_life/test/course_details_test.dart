import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/providers.dart';
import 'package:campus_life/ui/screens/course_details/course_details_screen.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Renders every Course Details tab against a seeded in-memory database,
/// in both languages, to catch layout/overflow errors.
void main() {
  late AppDatabase db;
  late int courseId;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    final sem = await db.startNewSemester(
      title: 'Fall',
      start: DateTime(2026, 9, 1),
      end: DateTime(2027, 1, 1),
    );
    courseId = await db.addCourse(
      CoursesCompanion.insert(
        semesterId: sem,
        title: 'Data Structures',
        code: 'CE204',
        instructor: 'Dr. Mohammadi',
        colorHex: '#2563EB',
        defaultRoom: const Value('102'),
        createdAt: DateTime(2026, 9, 1),
      ),
    );
    final soon = DateTime.now().add(const Duration(days: 2));
    final a = await db.addAssignment(
      AssignmentsCompanion.insert(
        courseId: courseId,
        title: 'HW3: AVL trees',
        originalDeadline: soon,
        createdAt: DateTime(2026, 11, 1),
      ),
      checklist: ['Insert & delete in BST', 'Traversals', 'AVL rotations'],
    );
    await db.extendDeadline(a, soon.add(const Duration(days: 3)), 'Agreed');
    final p = await db.addProject(
      courseId: courseId,
      title: 'Mini compiler',
      description: 'Term project',
    );
    final ph = await db.addPhase(
      projectId: p,
      title: 'Lexer',
      deadline: soon.add(const Duration(days: 9)),
    );
    await db.addTask(ph, 'Token types');
    await db.addExam(
      ExamsCompanion.insert(
        courseId: courseId,
        examType: 'midterm',
        examDate: soon.add(const Duration(days: 5)),
        classroom: 'Hall 2',
        seatNumber: const Value('42'),
        topics: const Value('BST, AVL, Heaps'),
      ),
    );
  });

  // Bounded so a failed test (with live queries) can never hang the run.
  tearDown(
    () => db.close().timeout(const Duration(seconds: 2), onTimeout: () {}),
  );

  /// Unmounts the screen and lets drift's stream-close timers fire.
  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> pump(WidgetTester tester, Locale locale) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: locale,
          supportedLocales: const [Locale('fa'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: CourseDetailsScreen(courseId: courseId),
        ),
      ),
    );
    // Let drift's stream queries deliver their first results.
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  for (final locale in const [Locale('en'), Locale('fa')]) {
    testWidgets('all tabs render (${locale.languageCode})', (tester) async {
      await pump(tester, locale);
      final en = locale.languageCode == 'en';

      // Overview
      expect(find.text('Data Structures'), findsOneWidget);
      expect(find.text('CE204'), findsOneWidget);

      // Assignments
      await tester.tap(
        find.widgetWithText(Tab, en ? 'Assignments' : 'تمرین‌ها'),
      );
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text('HW3: AVL trees'), findsOneWidget);
      expect(find.text('Traversals'), findsOneWidget);
      expect(find.text(en ? 'Extended' : 'تمدیدشده'), findsOneWidget);

      // Projects
      await tester.tap(find.widgetWithText(Tab, en ? 'Projects' : 'پروژه‌ها'));
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Mini compiler'), findsOneWidget);
      expect(find.textContaining('Lexer'), findsOneWidget);

      // Exams
      await tester.tap(find.widgetWithText(Tab, en ? 'Exams' : 'آزمون‌ها'));
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text(en ? 'Midterm' : 'میان‌ترم'), findsOneWidget);
      expect(find.text('AVL'), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
      await finish(tester);
    });
  }

  testWidgets('checking a checklist item updates progress', (tester) async {
    await pump(tester, const Locale('en'));
    await tester.tap(find.widgetWithText(Tab, 'Assignments'));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Checklist (0 of 3):'), findsOneWidget);

    await tester.tap(find.text('Traversals'));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Checklist (1 of 3):'), findsOneWidget);
    await finish(tester);
  });
}
