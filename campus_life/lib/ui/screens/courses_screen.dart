import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/dates.dart';
import '../../providers.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';
import 'course_details/course_details_screen.dart';
import 'course_form_sheet.dart';

class CoursesScreen extends ConsumerWidget {
  const CoursesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final semester = ref.watch(activeSemesterProvider).value;
    final courses = ref.watch(coursesProvider).value ?? const [];
    final assignments = ref.watch(assignmentsProvider).value ?? const [];
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(title: Text(s.courses)),
      floatingActionButton: semester == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => showFormSheet(
                context,
                CourseFormSheet(semesterId: semester.id),
              ),
              icon: const Icon(Icons.add_rounded),
              label: Text(s.addCourse),
            ),
      body: courses.isEmpty
          ? Center(
              child: Text(s.noCourses, style: TextStyle(color: muted)),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                Space.s16,
                Space.s8,
                Space.s16,
                96,
              ),
              itemCount: courses.length,
              separatorBuilder: (_, _) => const SizedBox(height: Space.s8),
              itemBuilder: (context, i) {
                final c = courses[i];
                final active = assignments
                    .where(
                      (a) => a.course.id == c.id && !a.assignment.isCompleted,
                    )
                    .length;
                return AccentCard(
                  accent: colorFromHex(c.colorHex),
                  onTap: () => CourseDetailsScreen.open(context, c.id),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: Space.s4),
                            Text(
                              [
                                for (final p in [c.code, c.instructor])
                                  if (p.isNotEmpty) p,
                                Dates.digits(s.credits(c.credits), s.isFa),
                              ].join(' • '),
                              style: TextStyle(color: muted),
                            ),
                            if (active > 0) ...[
                              const SizedBox(height: Space.s4),
                              Text(
                                Dates.digits(s.tasks(active), s.isFa),
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: muted),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
