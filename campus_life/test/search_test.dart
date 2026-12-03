import 'package:campus_life/core/l10n/strings.dart';
import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/domain/search.dart';
import 'package:campus_life/providers.dart';
import 'package:campus_life/ui/navigation.dart';
import 'package:campus_life/ui/screens/course_details/course_details_screen.dart';
import 'package:campus_life/ui/screens/search/search_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _ds = Course(
  id: 1,
  semesterId: 1,
  title: 'ساختمان داده‌ها',
  code: 'CE204',
  instructor: 'دکتر محمدی',
  credits: 3,
  colorHex: '#2563EB',
  createdAt: DateTime(2026, 9, 1),
);

AssignmentView _hw(int id, String title) => AssignmentView(
  assignment: Assignment(
    id: id,
    courseId: 1,
    title: title,
    originalDeadline: DateTime(2026, 11, 16),
    isCompleted: false,
    createdAt: DateTime(2026, 11, 1),
  ),
  course: _ds,
  checklistTotal: 0,
  checklistDone: 0,
);

void main() {
  final fa = S.forLanguage('fa');

  group('normalizeForSearch', () {
    test('Arabic letters, digits, half-spaces, case', () {
      expect(normalizeForSearch('كتاب علمي'), 'کتاب علمی');
      expect(normalizeForSearch('تمرین ۳'), 'تمرین 3');
      expect(normalizeForSearch('داده‌ها'), 'دادهها');
      expect(normalizeForSearch('  AVL   Tree '), 'avl tree');
    });
  });

  group('search', () {
    final src = SearchSource(
      courses: [_ds],
      assignments: [_hw(1, 'تمرین ۳: درخت‌های AVL'), _hw(2, 'تمرین ۴: هیپ')],
      exams: [
        (
          exam: Exam(
            id: 1,
            courseId: 1,
            examType: 'midterm',
            examDate: DateTime(2026, 11, 20, 9),
            classroom: 'تالار ۲',
            topics: 'heap, AVL',
            prepPercent: 0,
          ),
          course: _ds,
        ),
      ],
      events: [
        Event(
          id: 1,
          title: 'سمینار هوش مصنوعی',
          category: 'seminar',
          eventDate: DateTime(2026, 11, 18, 18),
          location: 'تالار اصلی',
          hasReminder: false,
        ),
      ],
    );

    List<String> titles(String q) =>
        search(q, src, fa).map((r) => r.title).toList();

    test('half-space typed as a space (or not at all) still matches', () {
      expect(titles('داده ها'), contains('ساختمان داده‌ها'));
      expect(titles('دادهها'), contains('ساختمان داده‌ها'));
    });

    test('Persian or Latin digits, any case, any word order', () {
      expect(titles('تمرین 3'), ['تمرین ۳: درخت‌های AVL']);
      expect(titles('avl تمرین'), ['تمرین ۳: درخت‌های AVL']);
    });

    test('searches other fields: course code, exam topics, locations', () {
      expect(search('ce204', src, fa).single.kind, SearchKind.course);
      expect(
        search('heap', src, fa).map((r) => r.kind),
        contains(SearchKind.exam),
      );
      expect(search('تالار', src, fa).map((r) => r.kind).toSet(), {
        SearchKind.exam,
        SearchKind.event,
      });
    });

    test('title matches rank above matches in other fields', () {
      final r = search('AVL', src, fa);
      expect(r.first.kind, SearchKind.assignment); // AVL in the title
      expect(r.last.kind, SearchKind.exam); // AVL only in the topics
    });

    test('empty query, nothing found', () {
      expect(search('   ', src, fa), isEmpty);
      expect(search('xyz', src, fa), isEmpty);
    });
  });

  group('SearchScreen', () {
    late AppDatabase db;
    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      final sem = await db.startNewSemester(
        title: 'Fall',
        start: DateTime(2026, 9, 1),
        end: DateTime(2027, 1, 20),
      );
      final c = await db.addCourse(
        CoursesCompanion.insert(
          semesterId: sem,
          title: 'ساختمان داده‌ها',
          code: 'CE204',
          instructor: 'Dr. M',
          colorHex: '#2563EB',
          createdAt: DateTime(2026, 9, 1),
        ),
      );
      await db.addAssignment(
        AssignmentsCompanion.insert(
          courseId: c,
          title: 'HW3: AVL trees',
          originalDeadline: DateTime(2026, 12, 20),
          createdAt: DateTime(2026, 11, 1),
        ),
      );
      final p = await db.addProject(
        courseId: c,
        title: 'Search engine',
        description: 'AVL index',
      );
      await db.addPhase(
        projectId: p,
        title: 'AVL index',
        deadline: DateTime(2026, 12, 25),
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
        testWidgets('type, filter, open ($lang, $phone)', (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = dpr;
          addTearDown(tester.view.reset);
          final en = lang == 'en';
          await tester.pumpWidget(
            ProviderScope(
              overrides: [databaseProvider.overrideWithValue(db)],
              child: MaterialApp(
                navigatorKey: appNavigatorKey,
                theme: AppTheme.light(),
                locale: Locale(lang),
                supportedLocales: const [Locale('fa'), Locale('en')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                home: const SearchScreen(),
              ),
            ),
          );
          await settle(tester);

          await tester.enterText(find.byType(TextField), 'avl');
          await settle(tester);
          expect(tester.takeException(), isNull);
          // Assignment + project + phase.
          expect(find.text('HW3: AVL trees'), findsOneWidget);
          expect(find.text('Search engine'), findsOneWidget);
          expect(find.text(en ? 'All (3)' : 'همه (۳)'), findsOneWidget);

          // Filter to projects only.
          // The chip row scrolls sideways: bring the chip into view first.
          final chip = find.text(en ? 'Projects (2)' : 'پروژه‌ها (۲)');
          await tester.scrollUntilVisible(
            chip,
            80,
            // The chip row's own scroller (the text field scrolls too).
            scrollable: find
                .ancestor(
                  of: find.byType(ChoiceChip).first,
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await settle(tester);
          await tester.tap(chip);
          await settle(tester);
          expect(find.text('HW3: AVL trees'), findsNothing);
          expect(find.text('Search engine'), findsOneWidget);

          // Tapping a result opens the course on the right tab.
          await tester.tap(find.text('Search engine'));
          await settle(tester);
          final details = tester.widget<CourseDetailsScreen>(
            find.byType(CourseDetailsScreen),
          );
          expect(details.initialTab, CourseDetailsScreen.projectsTab);

          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
        });
      }
    }

    testWidgets('no results message', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('en'),
            supportedLocales: const [Locale('fa'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const SearchScreen(),
          ),
        ),
      );
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'zzz');
      await settle(tester);
      expect(find.text('No results'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
