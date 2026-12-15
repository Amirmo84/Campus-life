import 'package:flutter/cupertino.dart';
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
import '../widgets/apple.dart';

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
  final kind = await showAppSheet<QuickAddKind>(
    context,
    (_) => _QuickAddSheet(hasCourses: courses.isNotEmpty),
    scrollControlled: false,
  );
  if (kind == null || !context.mounted) return;

  Course? course;
  if (kind
      case QuickAddKind.assignment ||
          QuickAddKind.exam ||
          QuickAddKind.project) {
    course = courses.length == 1
        ? courses.single
        : await showAppSheet<Course>(
            context,
            (_) => _CoursePicker(courses: courses),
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

    Widget tile(
      QuickAddKind kind,
      IconData icon,
      Color color,
      String label, {
      bool needsCourse = false,
    }) {
      final enabled = !needsCourse || hasCourses;
      return ListTile(
        enabled: enabled,
        leading: Opacity(
          opacity: enabled ? 1 : 0.4,
          child: IconBadge(icon, color: color),
        ),
        title: Text(label),
        subtitle: enabled ? null : Text(s.addCourseFirst),
        onTap: () => Navigator.pop(context, kind),
      );
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: Space.s16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(start: Space.s4),
              child: Text(
                s.quickAdd,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            GroupedSection(
              padding: const EdgeInsets.only(top: Space.s16),
              dividerIndent: 60,
              children: [
                tile(
                  QuickAddKind.assignment,
                  CupertinoIcons.doc_text_fill,
                  const Color(0xFFFF9500),
                  s.addAssignment,
                  needsCourse: true,
                ),
                tile(
                  QuickAddKind.exam,
                  CupertinoIcons.pencil_outline,
                  const Color(0xFF5856D6),
                  s.addExam,
                  needsCourse: true,
                ),
                tile(
                  QuickAddKind.project,
                  CupertinoIcons.square_stack_3d_up_fill,
                  const Color(0xFF30B0C7),
                  s.addProject,
                  needsCourse: true,
                ),
                tile(
                  QuickAddKind.session,
                  CupertinoIcons.clock_fill,
                  const Color(0xFF007AFF),
                  s.addSession,
                  needsCourse: true,
                ),
              ],
            ),
            GroupedSection(
              padding: const EdgeInsets.only(top: Space.s16),
              dividerIndent: 60,
              children: [
                tile(
                  QuickAddKind.event,
                  CupertinoIcons.sparkles,
                  const Color(0xFFFF2D55),
                  s.addEvent,
                ),
                tile(
                  QuickAddKind.course,
                  CupertinoIcons.book_fill,
                  const Color(0xFF34C759),
                  s.addCourse,
                ),
              ],
            ),
            const SizedBox(height: Space.s16),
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
              Space.s20,
              0,
              Space.s20,
              Space.s4,
            ),
            child: Text(
              s.whichCourse,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.s16,
              0,
              Space.s16,
              Space.s24,
            ),
            child: GroupedSection(
              padding: const EdgeInsets.only(top: Space.s8),
              dividerIndent: 52,
              children: [
                for (final c in courses)
                  ListTile(
                    leading: CircleAvatar(
                      radius: 7,
                      backgroundColor: colorFromHex(c.colorHex),
                    ),
                    minLeadingWidth: 22,
                    title: Text(c.title),
                    subtitle: c.code.isEmpty
                        ? null
                        : Text(c.code, style: TextStyle(color: muted)),
                    onTap: () => Navigator.pop(context, c),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
