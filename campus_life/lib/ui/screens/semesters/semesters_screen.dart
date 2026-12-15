import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/numbers.dart';
import '../../../data/database.dart';
import '../../../providers.dart';
import '../../widgets/common.dart';
import '../../widgets/forms.dart';
import 'archived_semester_screen.dart';
import 'semester_form_sheet.dart';

/// Semester management (design SCR_08): the current term, its end-of-term
/// flow, and the archive of previous terms.
class SemestersScreen extends ConsumerWidget {
  const SemestersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final active = ref.watch(activeSemesterProvider).value;
    final archived = ref.watch(archivedSemestersProvider).value ?? const [];
    final counts = ref.watch(courseCountsProvider).value ?? const {};

    Future<void> newSemester() async {
      // Starting a new term archives the current one: confirm first.
      if (active != null) {
        await confirmEndSemester(context, ref, active);
      } else {
        await showSemesterSheet(context);
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(s.semesters),
            Text(
              s.semestersSubtitle,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Space.s16, Space.s8, Space.s16, 32),
        children: [
          if (active == null)
            EmptyHint(s.noActiveSemester, icon: CupertinoIcons.book)
          else
            _ActiveSemesterCard(
              semester: active,
              courseCount: counts[active.id] ?? 0,
              onEnd: () => confirmEndSemester(context, ref, active),
              onEdit: () =>
                  showFormSheet(context, SemesterFormSheet(initial: active)),
            ),
          SectionHeader(s.previousSemesters),
          if (archived.isEmpty)
            EmptyHint(s.noArchivedSemesters, icon: CupertinoIcons.archivebox)
          else
            for (final sem in archived)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.s8),
                child: _ArchivedSemesterTile(
                  semester: sem,
                  courseCount: counts[sem.id] ?? 0,
                ),
              ),
          const SizedBox(height: Space.s16),
          FilledButton.icon(
            onPressed: newSemester,
            icon: const Icon(CupertinoIcons.add),
            label: Text(s.newSemester),
          ),
        ],
      ),
    );
  }
}

String semesterSummary(S s, Semester sem, int courseCount) => [
  if (sem.gpa != null)
    s.gpaLine(Dates.digits(sem.gpa!.toStringAsFixed(2), s.isFa)),
  Dates.digits(s.coursesCredits(courseCount, sem.totalCredits), s.isFa),
].join(' • ');

String semesterRange(Semester sem, bool fa) =>
    '${Dates.dayMonthYear(sem.startDate, fa)} – '
    '${Dates.dayMonthYear(sem.endDate, fa)}';

class _ActiveSemesterCard extends StatelessWidget {
  const _ActiveSemesterCard({
    required this.semester,
    required this.courseCount,
    required this.onEnd,
    required this.onEdit,
  });
  final Semester semester;
  final int courseCount;
  final VoidCallback onEnd;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final onC = scheme.onPrimaryContainer;
    return Container(
      padding: const EdgeInsets.all(Space.s16),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(Radii.full),
                ),
                child: Text(
                  s.currentSemester,
                  style: TextStyle(
                    color: scheme.onPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: Space.s8),
              Expanded(
                child: Text(
                  semester.title,
                  style: TextStyle(
                    color: onC,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
              IconButton(
                tooltip: s.editSemester,
                visualDensity: VisualDensity.compact,
                icon: Icon(CupertinoIcons.pencil, color: onC),
                onPressed: onEdit,
              ),
            ],
          ),
          const SizedBox(height: Space.s4),
          Text(
            semesterSummary(s, semester, courseCount),
            style: TextStyle(color: onC),
          ),
          Text(
            semesterRange(semester, s.isFa),
            style: TextStyle(color: onC.withValues(alpha: 0.8), fontSize: 12),
          ),
          const SizedBox(height: Space.s12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              backgroundColor: scheme.surface,
              foregroundColor: scheme.primary,
              side: BorderSide.none,
            ),
            onPressed: onEnd,
            icon: const Icon(CupertinoIcons.archivebox, size: 18),
            label: Text(s.endSemester),
          ),
        ],
      ),
    );
  }
}

class _ArchivedSemesterTile extends StatelessWidget {
  const _ArchivedSemesterTile({
    required this.semester,
    required this.courseCount,
  });
  final Semester semester;
  final int courseCount;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Space.s16,
          vertical: Space.s4,
        ),
        title: Text(
          semester.title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          semester.gpa == null
              ? '${s.gpaNotSet} • ${Dates.digits(s.coursesCredits(courseCount, semester.totalCredits), s.isFa)}'
              : semesterSummary(s, semester, courseCount),
        ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          color: scheme.onSurfaceVariant,
        ),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ArchivedSemesterScreen(semesterId: semester.id),
          ),
        ),
      ),
    );
  }
}

/// End-of-term dialog (design SCR_Sup_05). On confirm: archives [semester]
/// (with an optional final GPA) and opens the new-semester sheet.
Future<void> confirmEndSemester(
  BuildContext context,
  WidgetRef ref,
  Semester semester,
) async {
  final result = await showDialog<_EndSemesterResult>(
    context: context,
    builder: (context) => _EndSemesterDialog(initialGpa: semester.gpa),
  );
  if (result == null) return; // cancelled
  await ref
      .read(databaseProvider)
      .archiveSemester(semester.id, gpa: result.gpa);
  if (context.mounted) await showSemesterSheet(context);
}

class _EndSemesterResult {
  const _EndSemesterResult(this.gpa);
  final double? gpa;
}

/// Owns its text controller, so the field stays valid during the dialog's
/// closing animation.
class _EndSemesterDialog extends StatefulWidget {
  const _EndSemesterDialog({this.initialGpa});
  final double? initialGpa;

  @override
  State<_EndSemesterDialog> createState() => _EndSemesterDialogState();
}

class _EndSemesterDialogState extends State<_EndSemesterDialog> {
  final _form = GlobalKey<FormState>();
  late final _gpa = TextEditingController(
    text: widget.initialGpa?.toStringAsFixed(2),
  );

  @override
  void dispose() {
    _gpa.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final colors = context.appColors;
    return AlertDialog(
      icon: CircleAvatar(
        radius: 24,
        backgroundColor: colors.overdueBg,
        child: Icon(CupertinoIcons.archivebox, color: colors.overdueFg),
      ),
      title: Text(s.endSemesterTitle, textAlign: TextAlign.center),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              s.endSemesterBody,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: Space.s16),
            GpaField(controller: _gpa, label: s.finalGpa),
          ],
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(s.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: colors.overdueFg,
            foregroundColor: Colors.white,
          ),
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            final gpa = switch (parseGpa(_gpa.text)) {
              GpaValue(:final value) => value,
              _ => null,
            };
            Navigator.pop(context, _EndSemesterResult(gpa));
          },
          child: Text(s.archiveAndStart),
        ),
      ],
    );
  }
}
