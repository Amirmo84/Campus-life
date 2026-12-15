import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../providers.dart';
import '../../widgets/forms.dart';
import '../course_form_sheet.dart';
import 'assignments_tab.dart';
import 'exams_tab.dart';
import 'overview_tab.dart';
import 'projects_tab.dart';

/// Course Details (design SCR_03): header + 4 tabs.
class CourseDetailsScreen extends ConsumerWidget {
  const CourseDetailsScreen({
    super.key,
    required this.courseId,
    this.initialTab = 0,
  });
  final int courseId;
  final int initialTab;

  static const overviewTab = 0, assignmentsTab = 1, projectsTab = 2;
  static const examsTab = 3;

  static Future<void> open(BuildContext context, int courseId, {int tab = 0}) =>
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              CourseDetailsScreen(courseId: courseId, initialTab: tab),
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final course = ref.watch(courseProvider(courseId)).value;
    if (course == null) {
      // Loading, or the course was just deleted.
      return const Scaffold(body: Center(child: CupertinoActivityIndicator()));
    }
    final scheme = Theme.of(context).colorScheme;
    final c = context.appColors;

    return DefaultTabController(
      length: 4,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(course.title, overflow: TextOverflow.ellipsis),
              if (course.code.isNotEmpty || course.instructor.isNotEmpty)
                Text(
                  [
                    for (final p in [course.code, course.instructor])
                      if (p.isNotEmpty) p,
                  ].join(' • '),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          actions: [
            PopupMenuButton<String>(
              icon: const Icon(CupertinoIcons.ellipsis_circle),
              position: PopupMenuPosition.under,
              onSelected: (v) async {
                if (v == 'edit') {
                  await showFormSheet(
                    context,
                    CourseFormSheet(
                      semesterId: course.semesterId,
                      initial: course,
                    ),
                  );
                } else if (v == 'delete' &&
                    await confirmDelete(context, course.title)) {
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  await ref.read(databaseProvider).deleteCourse(course);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text(s.editCourse)),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    s.deleteCourse,
                    style: TextStyle(color: scheme.error),
                  ),
                ),
              ],
            ),
          ],
          // A segmented control: the raised segment slides along a track.
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(48),
            child: Container(
              height: 36,
              margin: const EdgeInsets.fromLTRB(Space.s16, 2, Space.s16, 10),
              padding: const EdgeInsets.all(2),
              decoration: ShapeDecoration(
                color: c.fill,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              child: TabBar(
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                tabs: [
                  Tab(text: s.tabOverview),
                  Tab(text: s.tabAssignments),
                  Tab(text: s.tabProjects),
                  Tab(text: s.tabExams),
                ],
              ),
            ),
          ),
        ),
        body: TabBarView(
          children: [
            OverviewTab(course: course),
            AssignmentsTab(course: course),
            ProjectsTab(course: course),
            ExamsTab(course: course),
          ],
        ),
      ),
    );
  }
}
