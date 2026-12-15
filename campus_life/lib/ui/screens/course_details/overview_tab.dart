import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../data/database.dart';
import '../../../providers.dart';
import '../../widgets/common.dart';
import 'course_details_screen.dart';

class OverviewTab extends ConsumerWidget {
  const OverviewTab({super.key, required this.course});
  final Course course;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final fa = s.isFa;
    final now = DateTime.now();
    final scheme = Theme.of(context).colorScheme;

    final sessions = (ref.watch(sessionsProvider).value ?? const [])
        .where((x) => x.course.id == course.id)
        .toList();
    final assignments =
        ref.watch(courseAssignmentsProvider(course.id)).value ?? const [];
    final projects =
        ref.watch(courseProjectsProvider(course.id)).value ?? const [];
    final exams = ref.watch(courseExamsProvider(course.id)).value ?? const [];

    final activeAssignments = assignments
        .where((a) => !a.assignment.isCompleted)
        .length;
    final nextExam = exams
        .where((e) => e.exam.examDate.isAfter(now))
        .firstOrNull;
    void goTo(int tab) => DefaultTabController.of(context).animateTo(tab);

    return ListView(
      padding: const EdgeInsets.all(Space.s16),
      children: [
        // Info card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(Space.s16),
            child: Column(
              children: [
                if (course.code.isNotEmpty)
                  _InfoRow(CupertinoIcons.number, s.courseCode, course.code),
                if (course.instructor.isNotEmpty)
                  _InfoRow(
                    CupertinoIcons.person,
                    s.instructor,
                    course.instructor,
                  ),
                _InfoRow(
                  CupertinoIcons.book,
                  s.creditsLabel,
                  Dates.digits(s.credits(course.credits), fa),
                ),
                if (course.defaultRoom != null)
                  _InfoRow(
                    CupertinoIcons.location,
                    s.room,
                    course.defaultRoom!,
                  ),
              ],
            ),
          ),
        ),

        // Summary tiles → jump to the matching tab
        SectionHeader(s.summary),
        Row(
          children: [
            _SummaryTile(
              icon: CupertinoIcons.doc_text,
              label: s.tabAssignments,
              value: Dates.digits(
                s.activeOf(activeAssignments, assignments.length),
                fa,
              ),
              onTap: () => goTo(CourseDetailsScreen.assignmentsTab),
            ),
            const SizedBox(width: Space.s8),
            _SummaryTile(
              icon: CupertinoIcons.square_stack_3d_down_right,
              label: s.tabProjects,
              value: Dates.digits(projects.length, fa),
              onTap: () => goTo(CourseDetailsScreen.projectsTab),
            ),
            const SizedBox(width: Space.s8),
            _SummaryTile(
              icon: CupertinoIcons.question_square,
              label: s.nextExam,
              value: nextExam == null
                  ? '—'
                  : Dates.dayMonth(nextExam.exam.examDate, fa),
              onTap: () => goTo(CourseDetailsScreen.examsTab),
            ),
          ],
        ),

        // Weekly sessions
        SectionHeader(s.weeklySessions),
        if (sessions.isEmpty)
          EmptyHint(s.noSessionsForCourse, icon: CupertinoIcons.square_grid_2x2)
        else
          Card(
            child: Column(
              children: [
                for (final x in sessions)
                  ListTile(
                    leading: Icon(
                      CupertinoIcons.clock,
                      color: colorFromHex(course.colorHex),
                    ),
                    title: Text(Dates.weekdayName(x.session.dayOfWeek, fa)),
                    subtitle: x.session.classroom.isEmpty
                        ? null
                        : Text(x.session.classroom),
                    trailing: Text(
                      Dates.digits(
                        '${x.session.startTime} - ${x.session.endTime}',
                        fa,
                      ),
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.icon, this.label, this.value);
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s4),
      child: Row(
        children: [
          Icon(icon, size: 20, color: muted),
          const SizedBox(width: Space.s12),
          Text(label, style: TextStyle(color: muted)),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(Space.s12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20, color: scheme.primary),
                const SizedBox(height: Space.s8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: Space.s4),
                Text(
                  value,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
