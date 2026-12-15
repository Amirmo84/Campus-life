import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/dates.dart';
import '../../providers.dart';
import '../widgets/apple.dart';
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

    final theme = Theme.of(context);
    final c = context.appColors;

    return LargeTitlePage(
      title: s.courses,
      floatingActionButton: semester == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => showFormSheet(
                context,
                CourseFormSheet(semesterId: semester.id),
              ),
              icon: const Icon(CupertinoIcons.add),
              label: Text(s.addCourse),
            ),
      slivers: [
        if (courses.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(CupertinoIcons.book, size: 44, color: c.label3),
                  const SizedBox(height: Space.s12),
                  Text(
                    s.noCourses,
                    style: theme.textTheme.bodyLarge?.copyWith(color: muted),
                  ),
                ],
              ),
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              Space.s16,
              Space.s8,
              Space.s16,
              bottomClearance(context),
            ),
            sliver: SliverList.separated(
              itemCount: courses.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final course = courses[i];
                final accent = colorFromHex(course.colorHex);
                final active = assignments
                    .where(
                      (a) =>
                          a.course.id == course.id && !a.assignment.isCompleted,
                    )
                    .length;
                return Pressable(
                  scale: 0.98,
                  onTap: () => CourseDetailsScreen.open(context, course.id),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: ShapeDecoration(
                      color: c.cell,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(Radii.lg),
                      ),
                    ),
                    child: Row(
                      children: [
                        _CourseBadge(course.title, accent),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                course.title,
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                [
                                  for (final p in [
                                    course.code,
                                    course.instructor,
                                  ])
                                    if (p.isNotEmpty) p,
                                  Dates.digits(
                                    s.credits(course.credits),
                                    s.isFa,
                                  ),
                                ].join(' • '),
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        if (active > 0)
                          Container(
                            margin: const EdgeInsetsDirectional.only(
                              start: Space.s8,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: ShapeDecoration(
                              color: accent.withValues(alpha: 0.12),
                              shape: const StadiumBorder(),
                            ),
                            child: Text(
                              Dates.digits(s.tasks(active), s.isFa),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: accent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        const SizedBox(width: 6),
                        Icon(CupertinoIcons.forward, size: 20, color: c.label3),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

/// The course's first letter on its color, softly graded.
class _CourseBadge extends StatelessWidget {
  const _CourseBadge(this.title, this.color);
  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final letter = title.trim().isEmpty ? '•' : title.trim().characters.first;
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(color, Colors.white, 0.18)!, color],
        ),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(13),
        ),
      ),
      child: Text(
        letter,
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
      ),
    );
  }
}
