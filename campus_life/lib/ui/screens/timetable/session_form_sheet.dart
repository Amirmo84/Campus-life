import 'package:drift/drift.dart' show Value;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../data/database.dart';
import '../../../domain/timetable.dart';
import '../../../providers.dart';
import '../../widgets/common.dart';
import '../../widgets/date_picker.dart';
import '../../widgets/forms.dart';

/// Add a weekly class on one or more days at the same time (one session per
/// day), or edit/delete [initial] (a single day). Warns live about clashes
/// with other sessions on the same day (saving is still allowed).
class SessionFormSheet extends ConsumerStatefulWidget {
  const SessionFormSheet({super.key, this.initial, required this.initialDay});
  final TimetableSession? initial;
  final int initialDay;

  @override
  ConsumerState<SessionFormSheet> createState() => _SessionFormSheetState();
}

class _SessionFormSheetState extends ConsumerState<SessionFormSheet> {
  final _form = GlobalKey<FormState>();
  late int? _courseId = widget.initial?.courseId;

  /// The chosen days. Adding allows several; editing exactly one.
  late Set<int> _days = {widget.initial?.dayOfWeek ?? widget.initialDay};
  bool get _adding => widget.initial == null;
  late int _start = toMinutes(widget.initial?.startTime ?? '08:00');
  late int _end = toMinutes(widget.initial?.endTime ?? '10:00');
  late final _classroom = TextEditingController(
    text: widget.initial?.classroom,
  );

  @override
  void dispose() {
    _classroom.dispose();
    super.dispose();
  }

  Future<void> _pickTime(bool isStart) async {
    final current = isStart ? _start : _end;
    final picked = await showAppTimePicker(
      context,
      TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked == null) return;
    final m = picked.hour * 60 + picked.minute;
    setState(() {
      if (isStart) {
        // Keep the session length when moving the start time.
        final length = _end - _start;
        _start = m;
        _end = (m + (length > 0 ? length : 90)).clamp(0, 23 * 60 + 59);
      } else {
        _end = m;
      }
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _end <= _start) return;
    final db = ref.read(databaseProvider);
    final initial = widget.initial;
    if (initial == null) {
      await db.addSessions([
        for (final day in _orderedDays)
          TimetableSessionsCompanion.insert(
            courseId: _courseId!,
            dayOfWeek: day,
            startTime: fromMinutes(_start),
            endTime: fromMinutes(_end),
            classroom: _classroom.text.trim(),
            repeatWeekly: const Value(true),
          ),
      ]);
    } else {
      await db.updateSession(
        initial.copyWith(
          courseId: _courseId,
          dayOfWeek: _days.single,
          startTime: fromMinutes(_start),
          endTime: fromMinutes(_end),
          classroom: _classroom.text.trim(),
        ),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  /// The chosen days, Saturday → Friday.
  List<int> get _orderedDays => _days.toList()..sort();

  void _toggleDay(int d) => setState(() {
    if (!_adding) {
      _days = {d};
    } else if (_days.contains(d)) {
      if (_days.length > 1) _days.remove(d); // keep at least one
    } else {
      _days.add(d);
    }
  });

  Future<void> _delete() async {
    final initial = widget.initial!;
    final s = S.of(context);
    if (!await confirmDelete(context, s.editSession)) return;
    await ref.read(databaseProvider).deleteSession(initial.id);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final fa = s.isFa;
    final scheme = Theme.of(context).colorScheme;
    final colors = context.appColors;
    final courses = ref.watch(coursesProvider).value ?? const [];
    final sessions = ref.watch(sessionsProvider).value ?? const [];

    if (courses.isEmpty) {
      return FormSheet(
        title: s.addSession,
        submitLabel: s.cancel,
        onSubmit: () => Navigator.pop(context),
        children: [EmptyHint(s.addCourseFirst, icon: CupertinoIcons.book)],
      );
    }

    final validRange = _end > _start;
    final clashes = validRange
        ? [
            for (final day in _orderedDays)
              for (final x in sessions)
                if (clashesWith(
                  (
                    id: widget.initial?.id ?? -1,
                    day: day,
                    start: fromMinutes(_start),
                    end: fromMinutes(_end),
                  ),
                  [x.session.slot],
                ).isNotEmpty)
                  x,
          ]
        : const <SessionWithCourse>[];
    // With several days, say which day each clash is on.
    final namedDays = _days.length > 1;

    return FormSheet(
      formKey: _form,
      title: widget.initial == null ? s.addSession : s.editSession,
      submitLabel: clashes.isEmpty ? s.save : s.saveAnyway,
      onSubmit: _save,
      children: [
        DropdownButtonFormField<int>(
          initialValue: _courseId,
          // Gives items a bounded width so long course names ellipsize.
          isExpanded: true,
          decoration: InputDecoration(labelText: s.course),
          validator: (v) => v == null ? s.required : null,
          items: [
            for (final c in courses)
              DropdownMenuItem(
                value: c.id,
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 6,
                      backgroundColor: colorFromHex(c.colorHex),
                    ),
                    const SizedBox(width: Space.s8),
                    Flexible(
                      child: Text(c.title, overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              ),
          ],
          onChanged: (id) => setState(() {
            _courseId = id;
            // Prefill the room from the course's default, if still empty.
            final room = courses.firstWhere((c) => c.id == id).defaultRoom;
            if (_classroom.text.trim().isEmpty && room != null) {
              _classroom.text = room;
            }
          }),
        ),
        Text(_adding ? s.daysHint : s.day),
        Wrap(
          spacing: Space.s4,
          runSpacing: Space.s4,
          children: [
            for (final d in Dates.weekOrder(
              ref.watch(weekStartProvider).firstDay,
            ))
              ChoiceChip(
                label: Text(Dates.weekdayShort(d, fa)),
                selected: _days.contains(d),
                showCheckmark: _adding,
                onSelected: (_) => _toggleDay(d),
              ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: _TimeField(
                label: s.startTime,
                minutes: _start,
                onTap: () => _pickTime(true),
              ),
            ),
            const SizedBox(width: Space.s8),
            Expanded(
              child: _TimeField(
                label: s.endTime,
                minutes: _end,
                onTap: () => _pickTime(false),
                error: validRange ? null : s.endAfterStart,
              ),
            ),
          ],
        ),
        TextFormField(
          controller: _classroom,
          decoration: InputDecoration(
            labelText: '${s.classroom} (${s.optional})',
          ),
        ),
        if (clashes.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(Space.s12),
            decoration: BoxDecoration(
              color: colors.overdueBg,
              borderRadius: BorderRadius.circular(Radii.md),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(CupertinoIcons.exclamationmark_triangle, color: colors.overdueFg),
                const SizedBox(width: Space.s8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final x in clashes)
                        Text(
                          (namedDays
                                  ? '${Dates.weekdayShort(x.session.dayOfWeek, fa)}: '
                                  : '') +
                              s.clashWith(
                                x.course.title,
                                Dates.digits(
                                  '${x.session.startTime}-${x.session.endTime}',
                                  fa,
                                ),
                              ),
                          style: TextStyle(color: colors.overdueFg),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (widget.initial != null)
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: scheme.error),
            onPressed: _delete,
            icon: const Icon(CupertinoIcons.trash),
            label: Text(s.delete),
          ),
      ],
    );
  }
}

class _TimeField extends StatelessWidget {
  const _TimeField({
    required this.label,
    required this.minutes,
    required this.onTap,
    this.error,
  });
  final String label;
  final int minutes;
  final VoidCallback onTap;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(Radii.md),
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          errorText: error,
          errorMaxLines: 2,
          suffixIcon: const Icon(CupertinoIcons.clock),
        ),
        child: Text(Dates.digits(fromMinutes(minutes), S.of(context).isFa)),
      ),
    );
  }
}
