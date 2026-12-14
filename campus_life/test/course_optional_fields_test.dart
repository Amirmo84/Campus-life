import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/domain/search.dart';
import 'package:campus_life/core/l10n/strings.dart';
import 'package:campus_life/providers.dart';
import 'package:campus_life/ui/screens/courses_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Only the course name is required; a course without a code or an
/// instructor must not leave empty labels or stray "•" separators.
void main() {
  late AppDatabase db;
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

  testWidgets('add a course with only its name', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.runAsync(
      () => db.startNewSemester(
        title: 'Fall',
        start: DateTime(2026, 9, 1),
        end: DateTime(2027, 1, 20),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('en'),
          supportedLocales: const [Locale('fa'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const CoursesScreen(),
        ),
      ),
    );
    await settle(tester);

    await tester.tap(find.text('Add course'));
    await settle(tester);
    expect(find.text('Course code (Optional)'), findsOneWidget);
    expect(find.text('Instructor (Optional)'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Course title'),
      'Physical Education',
    );
    await tester.tap(find.text('Save'));
    await settle(tester);

    // Saved, and the form closed (no "required" error blocked it).
    final course = (await tester.runAsync(
      () => db.select(db.courses).getSingle(),
    ))!;
    expect((course.code, course.instructor), ('', ''));
    expect(find.text('Required'), findsNothing);

    // Courses list: just the credits, no leading separators.
    expect(find.text('3 credits'), findsOneWidget);
    expect(find.textContaining('•'), findsNothing);

    // Details: no code/instructor subtitle or overview rows.
    await tester.tap(find.text('Physical Education'));
    await settle(tester);
    expect(find.text('Course code'), findsNothing);
    expect(find.text('Instructor'), findsNothing);
    expect(find.textContaining(' • '), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  test('search lists a course without code or instructor cleanly', () {
    final course = Course(
      id: 1,
      semesterId: 1,
      title: 'Physical Education',
      code: '',
      instructor: '',
      credits: 1,
      colorHex: '#2563EB',
      createdAt: DateTime(2026, 9, 1),
    );
    final r = search(
      'physical',
      SearchSource(courses: [course]),
      S.forLanguage('en'),
    ).single;
    expect(r.subtitle, '');
  });
}
