import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/ui/screens/course_details/assignments_tab.dart';
import 'package:campus_life/ui/screens/course_details/exams_tab.dart';
import 'package:campus_life/ui/screens/course_details/projects_tab.dart';
import 'package:campus_life/ui/screens/course_form_sheet.dart';
import 'package:campus_life/ui/screens/events/event_form_sheet.dart';
import 'package:campus_life/ui/screens/profile_screen.dart';
import 'package:campus_life/ui/screens/semesters/semester_form_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every form sheet must fit on real phone widths in both languages without
/// overflowing (regression test for the add-course credits row).
void main() {
  final assignment = Assignment(
    id: 1,
    courseId: 1,
    title: 'تمرین ۳: درخت جستجو و AVL',
    originalDeadline: DateTime(2026, 11, 13, 23, 59),
    isCompleted: false,
    createdAt: DateTime(2026, 11, 1),
  );

  final sheets = <String, Widget>{
    'course': const CourseFormSheet(semesterId: 1),
    'assignment': const AssignmentFormSheet(courseId: 1),
    'extend deadline': ExtendDeadlineSheet(assignment: assignment),
    'project': const ProjectFormSheet(courseId: 1),
    'phase': const PhaseFormSheet(projectId: 1),
    'exam': const ExamFormSheet(courseId: 1),
    'event': const EventFormSheet(),
    'profile': const ProfileFormSheet(),
    'new semester': const SemesterFormSheet(),
    'edit semester': SemesterFormSheet(
      initial: Semester(
        id: 1,
        title: 'نیم‌سال اول ۱۴۰۵-۱۴۰۶',
        startDate: DateTime(2026, 9, 23),
        endDate: DateTime(2027, 1, 20),
        isArchived: false,
        gpa: 18.45,
        totalCredits: 18,
        createdAt: DateTime(2026, 9, 1),
      ),
    ),
  };

  // Physical pixels + density -> logical width.
  const phones = {
    'Samsung A51 (411dp)': (Size(1080, 2400), 2.625),
    'small phone (360dp)': (Size(1080, 2280), 3.0),
  };

  for (final MapEntry(key: phone, value: (size, dpr)) in phones.entries) {
    for (final lang in ['fa', 'en']) {
      for (final MapEntry(key: name, value: sheet) in sheets.entries) {
        testWidgets('$name sheet fits on $phone ($lang)', (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = dpr;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            ProviderScope(
              child: MaterialApp(
                theme: AppTheme.light(),
                locale: Locale(lang),
                supportedLocales: const [Locale('fa'), Locale('en')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                home: Scaffold(body: sheet),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
