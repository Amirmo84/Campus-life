import 'package:flutter/material.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/dates.dart';
import '../../data/database.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';
import 'course_details/assignments_tab.dart';
import 'course_details/exams_tab.dart';
import 'course_details/projects_tab.dart';
import 'course_form_sheet.dart';
import 'events/event_form_sheet.dart';
import 'timetable/session_form_sheet.dart';

/// What the dashboard's quick-add button can create (Product Overview
/// §3.1: "shortcuts for quickly recording a new activity").
enum QuickAddKind { assignment, exam, project, session, event, course }

/// Quick add: pick what to create, pick its course when it belongs to one
/// (skipped when there's only one), then the usual form opens.
Future<void> showQuickAdd(
  BuildContext context, {
  required Semester semester,
  required List<Course> courses,
}) async {
  final kind = await showModalBottomSheet<QuickAddKind>(
    context: context,
    showDragHandle: true,
    builder: (_) => _QuickAddSheet(hasCourses: courses.isNotEmpty),
  );
  if (kind == null || !context.mounted) return;

  Course? course;
  if (kind
      case QuickAddKind.assignment ||
          QuickAddKind.exam ||
          QuickAddKind.project) {
    course = courses.length == 1
        ? courses.single
        : await showModalBottomSheet<Course>(
            context: context,
            showDragHandle: true,
            isScrollControlled: true,
            builder: (_) => _CoursePicker(courses: courses),
          );
    if (course == null || !context.mounted) return;
  }

  final Widget sheet = switch (kind) {
    QuickAddKind.assignment => AssignmentFormSheet(courseId: course!.id),
    QuickAddKind.exam => ExamFormSheet(courseId: course!.id),
    QuickAddKind.project => ProjectFormSheet(courseId: course!.id),
    QuickAddKind.session => SessionFormSheet(
      initialDay: Dates.persianWeekday(DateTime.now()),
    ),
    QuickAddKind.event => EventFormSheet(initialDate: DateTime.now()),
    QuickAddKind.course => CourseFormSheet(semesterId: semester.id),
  };
  await showFormSheet<void>(context, sheet);
}

class _QuickAddSheet extends StatelessWidget {
  const _QuickAddSheet({required this.hasCourses});
  final bool hasCourses;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;

    Widget tile(
      QuickAddKind kind,
      IconData icon,
      String label, {
      bool needsCourse = false,
    }) {
      final enabled = !needsCourse || hasCourses;
      return ListTile(
        enabled: enabled,
        leading: CircleAvatar(
          backgroundColor: scheme.primaryContainer,
          foregroundColor: scheme.onPrimaryContainer,
          child: Icon(icon, size: 20),
        ),
        title: Text(label),
        subtitle: enabled ? null : Text(s.addCourseFirst),
        onTap: () => Navigator.pop(context, kind),
      );
    }

    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.s24,
                0,
                Space.s24,
                Space.s8,
              ),
              child: Text(
                s.quickAdd,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            tile(
              QuickAddKind.assignment,
              Icons.assignment_outlined,
              s.addAssignment,
              needsCourse: true,
            ),
            tile(
              QuickAddKind.exam,
              Icons.quiz_outlined,
              s.addExam,
              needsCourse: true,
            ),
            tile(
              QuickAddKind.project,
              Icons.account_tree_outlined,
              s.addProject,
              needsCourse: true,
            ),
            tile(
              QuickAddKind.session,
              Icons.schedule_rounded,
              s.addSession,
              needsCourse: true,
            ),
            tile(QuickAddKind.event, Icons.event_outlined, s.addEvent),
            tile(QuickAddKind.course, Icons.menu_book_outlined, s.addCourse),
            const SizedBox(height: Space.s8),
          ],
        ),
      ),
    );
  }
}

class _CoursePicker extends StatelessWidget {
  const _CoursePicker({required this.courses});
  final List<Course> courses;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: courses.length > 5 ? 0.6 : 0.45,
      maxChildSize: 0.9,
      builder: (context, scroll) => ListView(
        controller: scroll,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.s24,
              0,
              Space.s24,
              Space.s8,
            ),
            child: Text(
              s.whichCourse,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          for (final c in courses)
            ListTile(
              leading: CircleAvatar(
                radius: 8,
                backgroundColor: colorFromHex(c.colorHex),
              ),
              title: Text(c.title),
              subtitle: c.code.isEmpty
                  ? null
                  : Text(c.code, style: TextStyle(color: muted)),
              onTap: () => Navigator.pop(context, c),
            ),
        ],
      ),
    );
  }
}
