import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../providers.dart';
import '../../widgets/common.dart';
import '../../widgets/forms.dart';
import '../course_details/course_details_screen.dart';
import 'semester_form_sheet.dart';
import 'semesters_screen.dart';

/// A past semester kept for reference (Product Overview §8): its summary and
/// courses. Each course opens the normal Course Details screen.
class ArchivedSemesterScreen extends ConsumerWidget {
  const ArchivedSemesterScreen({super.key, required this.semesterId});
  final int semesterId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final fa = s.isFa;
    final scheme = Theme.of(context).colorScheme;
    final semester = (ref.watch(archivedSemestersProvider).value ?? const [])
        .where((x) => x.id == semesterId)
        .firstOrNull;
    if (semester == null) {
      // Loading, or just deleted.
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final courses =
        ref.watch(semesterCoursesProvider(semesterId)).value ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(semester.title, overflow: TextOverflow.ellipsis),
            Text(
              s.archived,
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
            onSelected: (v) async {
              if (v == 'edit') {
                await showFormSheet(
                  context,
                  SemesterFormSheet(initial: semester),
                );
              } else if (v == 'delete') {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: Text(s.deleteSemester),
                    content: Text(s.deleteSemesterConfirm(semester.title)),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: Text(s.cancel),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: scheme.error,
                          foregroundColor: scheme.onError,
                        ),
                        onPressed: () => Navigator.pop(context, true),
                        child: Text(s.delete),
                      ),
                    ],
                  ),
                );
                if (ok == true && context.mounted) {
                  Navigator.pop(context);
                  await ref.read(databaseProvider).deleteSemester(semester.id);
                }
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text(s.editSemester)),
              PopupMenuItem(
                value: 'delete',
                child: Text(
                  s.deleteSemester,
                  style: TextStyle(color: scheme.error),
                ),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Space.s16, Space.s8, Space.s16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Space.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    semester.gpa == null
                        ? s.gpaNotSet
                        : s.gpaLine(
                            Dates.digits(semester.gpa!.toStringAsFixed(2), fa),
                          ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: Space.s4),
                  Text(
                    Dates.digits(
                      s.coursesCredits(courses.length, semester.totalCredits),
                      fa,
                    ),
                  ),
                  Text(
                    semesterRange(semester, fa),
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SectionHeader(s.courses),
          if (courses.isEmpty)
            EmptyHint(s.noCourses, icon: CupertinoIcons.book)
          else
            for (final c in courses)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.s8),
                child: AccentCard(
                  accent: colorFromHex(c.colorHex),
                  onTap: () => CourseDetailsScreen.open(context, c.id),
                  child: Text(
                    [
                      c.title,
                      if (c.code.isNotEmpty) c.code,
                      Dates.digits(s.credits(c.credits), fa),
                    ].join(' • '),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
