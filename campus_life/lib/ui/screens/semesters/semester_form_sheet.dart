import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/numbers.dart';
import '../../../data/database.dart';
import '../../../providers.dart';
import '../../widgets/forms.dart';

/// Opens the sheet that starts a new semester. Starting one archives the
/// current semester, so callers confirm that first (see
/// `confirmEndSemester`).
Future<void> showSemesterSheet(BuildContext context) =>
    showFormSheet(context, const SemesterFormSheet());

/// Create a semester, or edit [initial] (title, dates and GPA).
class SemesterFormSheet extends ConsumerStatefulWidget {
  const SemesterFormSheet({super.key, this.initial});
  final Semester? initial;

  @override
  ConsumerState<SemesterFormSheet> createState() => _SemesterFormSheetState();
}

class _SemesterFormSheetState extends ConsumerState<SemesterFormSheet> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _gpa = TextEditingController(
    text: widget.initial?.gpa?.toStringAsFixed(2),
  );
  late DateTime _start = widget.initial?.startDate ?? _today();
  late DateTime _end =
      widget.initial?.endDate ?? _today().add(const Duration(days: 120));
  String? _dateError;

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  bool get _editing => widget.initial != null;

  @override
  void dispose() {
    _title.dispose();
    _gpa.dispose();
    super.dispose();
  }

  Future<void> _pick(bool start) async {
    // TODO: swap for a Jalali date picker (persian_datetime_picker).
    final picked = await showDatePicker(
      context: context,
      initialDate: start ? _start : _end,
      firstDate: DateTime(2015),
      lastDate: DateTime(2040),
    );
    if (picked == null) return;
    setState(() {
      start ? _start = picked : _end = picked;
      _dateError = null;
    });
  }

  Future<void> _save() async {
    final s = S.of(context);
    final valid = _form.currentState!.validate();
    if (!_end.isAfter(_start)) {
      setState(() => _dateError = s.endMustBeAfterStart);
      return;
    }
    if (!valid) return;

    final db = ref.read(databaseProvider);
    final title = _title.text.trim();
    final initial = widget.initial;
    if (initial == null) {
      await db.startNewSemester(title: title, start: _start, end: _end);
    } else {
      final gpa = switch (parseGpa(_gpa.text)) {
        GpaValue(:final value) => value,
        _ => null,
      };
      await db.updateSemester(
        initial.copyWith(
          title: title,
          startDate: _start,
          endDate: _end,
          gpa: Value(gpa),
        ),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final fa = s.isFa;
    return FormSheet(
      formKey: _form,
      title: _editing ? s.editSemester : s.createSemester,
      submitLabel: s.save,
      onSubmit: _save,
      children: [
        TextFormField(
          controller: _title,
          autofocus: !_editing,
          validator: (v) => requiredValidator(context, v),
          decoration: InputDecoration(
            labelText: s.semesterTitle,
            hintText: s.semesterTitleHint,
          ),
        ),
        Row(
          children: [
            Expanded(
              child: _DateBox(
                label: s.startDate,
                value: Dates.dayMonthYear(_start, fa),
                onTap: () => _pick(true),
              ),
            ),
            const SizedBox(width: Space.s8),
            Expanded(
              child: _DateBox(
                label: s.endDate,
                value: Dates.dayMonthYear(_end, fa),
                onTap: () => _pick(false),
                error: _dateError,
              ),
            ),
          ],
        ),
        if (_editing) GpaField(controller: _gpa, label: s.gpaLabel),
      ],
    );
  }
}

class _DateBox extends StatelessWidget {
  const _DateBox({
    required this.label,
    required this.value,
    required this.onTap,
    this.error,
  });
  final String label;
  final String value;
  final VoidCallback onTap;
  final String? error;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(Radii.md),
    onTap: onTap,
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        errorText: error,
        errorMaxLines: 2,
        suffixIcon: const Icon(Icons.event_rounded),
      ),
      child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis),
    ),
  );
}

/// Optional GPA input (0–20). Accepts Persian digits and "٫".
class GpaField extends StatelessWidget {
  const GpaField({super.key, required this.controller, required this.label});
  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    validator: (v) =>
        parseGpa(v ?? '') is GpaInvalid ? S.of(context).gpaRange : null,
    decoration: InputDecoration(labelText: label, hintText: '18.45'),
  );
}
