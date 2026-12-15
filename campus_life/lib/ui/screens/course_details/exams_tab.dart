import 'package:drift/drift.dart' show Value;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../data/database.dart';
import '../../../providers.dart';
import '../../widgets/common.dart';
import '../../widgets/forms.dart';

const examTypes = ['quiz', 'midterm', 'final'];

class ExamsTab extends ConsumerWidget {
  const ExamsTab({super.key, required this.course});
  final Course course;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final list = ref.watch(courseExamsProvider(course.id)).value ?? const [];

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-exam',
        onPressed: () =>
            showFormSheet(context, ExamFormSheet(courseId: course.id)),
        icon: const Icon(CupertinoIcons.add),
        label: Text(s.addExam),
      ),
      body: list.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(Space.s16),
                child: EmptyHint(s.noExams2, icon: CupertinoIcons.question_square),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                Space.s16,
                Space.s16,
                Space.s16,
                96,
              ),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: Space.s12),
              itemBuilder: (_, i) => _ExamCard(exam: list[i].exam),
            ),
    );
  }
}

class _ExamCard extends ConsumerStatefulWidget {
  const _ExamCard({required this.exam});
  final Exam exam;

  @override
  ConsumerState<_ExamCard> createState() => _ExamCardState();
}

class _ExamCardState extends ConsumerState<_ExamCard> {
  /// Local slider value while dragging; saved to the DB on release.
  late double _prep = widget.exam.prepPercent.toDouble();

  @override
  void didUpdateWidget(covariant _ExamCard old) {
    super.didUpdateWidget(old);
    if (old.exam.prepPercent != widget.exam.prepPercent) {
      _prep = widget.exam.prepPercent.toDouble();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final fa = s.isFa;
    final scheme = Theme.of(context).colorScheme;
    final colors = context.appColors;
    final e = widget.exam;
    final now = DateTime.now();
    final isPast = e.examDate.isBefore(now);
    final days = Dates.daysUntil(e.examDate, now);
    final topics = (e.topics ?? '')
        .split(RegExp(r'[,،]'))
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    final prepColor = _prep >= 70
        ? colors.success
        : _prep >= 40
        ? colors.warning
        : scheme.error;

    return Opacity(
      opacity: isPast ? 0.6 : 1,
      child: AccentCard(
        accent: scheme.tertiary,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.tertiary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(Radii.sm),
                  ),
                  child: Text(
                    s.examType(e.examType),
                    style: TextStyle(
                      color: scheme.tertiary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: Space.s8),
                Expanded(
                  child: Text(
                    isPast ? s.past : Dates.digits(s.daysLeft(days), fa),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: !isPast && days <= 3
                          ? colors.overdueFg
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (v) async {
                    final db = ref.read(databaseProvider);
                    if (v == 'edit') {
                      await showFormSheet(
                        context,
                        ExamFormSheet(courseId: e.courseId, initial: e),
                      );
                    } else if (v == 'delete' &&
                        await confirmDelete(
                          context,
                          s.examLabel(e.examType, e.title),
                        )) {
                      await db.deleteExam(e.id);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'edit', child: Text(s.edit)),
                    PopupMenuItem(value: 'delete', child: Text(s.delete)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: Space.s8),
            if (e.title != null)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.s4),
                child: Text(
                  e.title!,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            _IconLine(
              CupertinoIcons.calendar,
              '${Dates.fullDate(e.examDate, fa)} • '
              '${Dates.time(e.examDate, fa)}',
            ),
            if (e.classroom.isNotEmpty || e.seatNumber != null)
              _IconLine(
                Icons.place_outlined,
                [
                  if (e.classroom.isNotEmpty) e.classroom,
                  if (e.seatNumber != null)
                    s.seat(Dates.digits(e.seatNumber!, fa)),
                ].join(' • '),
              ),
            if (topics.isNotEmpty) ...[
              const SizedBox(height: Space.s8),
              Wrap(
                spacing: Space.s4,
                runSpacing: Space.s4,
                children: [
                  for (final t in topics)
                    Chip(
                      label: Text(t),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                ],
              ),
            ],
            if (e.description != null) ...[
              const SizedBox(height: Space.s8),
              Text(e.description!),
            ],
            const SizedBox(height: Space.s12),
            Text(
              Dates.digits(s.prep(_prep.round()), fa),
              style: TextStyle(fontWeight: FontWeight.w600, color: prepColor),
            ),
            Slider(
              value: _prep,
              max: 100,
              divisions: 20,
              activeColor: prepColor,
              label: Dates.digits('${_prep.round()}', fa),
              onChanged: (v) => setState(() => _prep = v),
              onChangeEnd: (v) =>
                  ref.read(databaseProvider).setExamPrep(e.id, v.round()),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconLine extends StatelessWidget {
  const _IconLine(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: muted),
          const SizedBox(width: Space.s8),
          Expanded(
            child: Text(text, style: TextStyle(color: muted)),
          ),
        ],
      ),
    );
  }
}

class ExamFormSheet extends ConsumerStatefulWidget {
  const ExamFormSheet({super.key, required this.courseId, this.initial});
  final int courseId;
  final Exam? initial;

  @override
  ConsumerState<ExamFormSheet> createState() => _ExamFormSheetState();
}

class _ExamFormSheetState extends ConsumerState<ExamFormSheet> {
  final _form = GlobalKey<FormState>();
  late String _type = widget.initial?.examType ?? 'midterm';
  late DateTime _date =
      widget.initial?.examDate ??
      DateTime.now()
          .add(const Duration(days: 14))
          .copyWith(
            hour: 9,
            minute: 0,
            second: 0,
            millisecond: 0,
            microsecond: 0,
          );
  late final _classroom = TextEditingController(
    text: widget.initial?.classroom,
  );
  late final _seat = TextEditingController(text: widget.initial?.seatNumber);
  late final _topics = TextEditingController(text: widget.initial?.topics);
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _description = TextEditingController(
    text: widget.initial?.description,
  );

  @override
  void dispose() {
    _classroom.dispose();
    _seat.dispose();
    _topics.dispose();
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final db = ref.read(databaseProvider);
    final initial = widget.initial;
    if (initial == null) {
      await db.addExam(
        ExamsCompanion.insert(
          courseId: widget.courseId,
          examType: _type,
          examDate: _date,
          classroom: _classroom.text.trim(),
          seatNumber: Value(nullIfBlank(_seat.text)),
          topics: Value(nullIfBlank(_topics.text)),
          title: Value(nullIfBlank(_title.text)),
          description: Value(nullIfBlank(_description.text)),
        ),
      );
    } else {
      await db.updateExam(
        initial.copyWith(
          examType: _type,
          examDate: _date,
          classroom: _classroom.text.trim(),
          seatNumber: Value(nullIfBlank(_seat.text)),
          topics: Value(nullIfBlank(_topics.text)),
          title: Value(nullIfBlank(_title.text)),
          description: Value(nullIfBlank(_description.text)),
        ),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return FormSheet(
      formKey: _form,
      title: widget.initial == null ? s.addExam : s.editExam,
      submitLabel: s.save,
      onSubmit: _save,
      children: [
        Text(s.examTypeLabel),
        SegmentedButton<String>(
          segments: [
            for (final t in examTypes)
              ButtonSegment(value: t, label: Text(s.examType(t))),
          ],
          selected: {_type},
          onSelectionChanged: (v) => setState(() => _type = v.first),
        ),
        TextFormField(
          controller: _title,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: '${s.examTitleLabel} (${s.optional})',
            hintText: s.examTitleHint,
          ),
        ),
        DateTimeField(
          label: s.examDate,
          value: _date,
          onChanged: (d) => setState(() => _date = d),
        ),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: TextFormField(
                controller: _classroom,
                decoration: InputDecoration(
                  labelText: '${s.classroom} (${s.optional})',
                ),
              ),
            ),
            const SizedBox(width: Space.s8),
            Expanded(
              child: TextFormField(
                controller: _seat,
                decoration: InputDecoration(labelText: s.seatNumber),
              ),
            ),
          ],
        ),
        TextFormField(
          controller: _topics,
          minLines: 1,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: '${s.topics} (${s.optional})',
            hintText: s.topicsHint,
          ),
        ),
        TextFormField(
          controller: _description,
          minLines: 1,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: '${s.description} (${s.optional})',
          ),
        ),
      ],
    );
  }
}
