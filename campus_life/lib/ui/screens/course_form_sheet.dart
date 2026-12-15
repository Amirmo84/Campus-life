import 'package:drift/drift.dart' show Value;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/dates.dart';
import '../../data/database.dart';
import '../../providers.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';

/// Add a course to [semesterId], or edit [initial] when given.
class CourseFormSheet extends ConsumerStatefulWidget {
  const CourseFormSheet({super.key, required this.semesterId, this.initial});
  final int semesterId;
  final Course? initial;

  @override
  ConsumerState<CourseFormSheet> createState() => _CourseFormSheetState();
}

class _CourseFormSheetState extends ConsumerState<CourseFormSheet> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _code = TextEditingController(text: widget.initial?.code);
  late final _instructor = TextEditingController(
    text: widget.initial?.instructor,
  );
  late final _room = TextEditingController(text: widget.initial?.defaultRoom);
  late int _credits = widget.initial?.credits ?? 3;
  late String _color = widget.initial?.colorHex ?? courseColors.first;

  @override
  void dispose() {
    for (final c in [_title, _code, _instructor, _room]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final db = ref.read(databaseProvider);
    final initial = widget.initial;
    if (initial == null) {
      await db.addCourse(
        CoursesCompanion.insert(
          semesterId: widget.semesterId,
          title: _title.text.trim(),
          code: _code.text.trim(),
          instructor: _instructor.text.trim(),
          credits: Value(_credits),
          colorHex: _color,
          defaultRoom: Value(nullIfBlank(_room.text)),
          createdAt: DateTime.now(),
        ),
      );
    } else {
      await db.updateCourse(
        initial.copyWith(
          title: _title.text.trim(),
          code: _code.text.trim(),
          instructor: _instructor.text.trim(),
          credits: _credits,
          colorHex: _color,
          defaultRoom: Value(nullIfBlank(_room.text)),
        ),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    String? req(String? v) => requiredValidator(context, v);

    return FormSheet(
      formKey: _form,
      title: widget.initial == null ? s.addCourse : s.editCourse,
      submitLabel: s.save,
      onSubmit: _save,
      children: [
        TextFormField(
          controller: _title,
          validator: req,
          decoration: InputDecoration(labelText: s.courseTitle),
        ),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _code,
                decoration: InputDecoration(
                  labelText: '${s.courseCode} (${s.optional})',
                ),
              ),
            ),
            const SizedBox(width: Space.s8),
            Expanded(
              child: TextFormField(
                controller: _room,
                decoration: InputDecoration(labelText: s.room),
              ),
            ),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: TextFormField(
                controller: _instructor,
                decoration: InputDecoration(
                  labelText: '${s.instructor} (${s.optional})',
                ),
              ),
            ),
            const SizedBox(width: Space.s8),
            Expanded(
              child: DropdownButtonFormField<int>(
                initialValue: _credits,
                decoration: InputDecoration(labelText: s.creditsLabel),
                items: [
                  for (var i = 1; i <= 6; i++)
                    DropdownMenuItem(
                      value: i,
                      child: Text(Dates.digits(i, s.isFa)),
                    ),
                ],
                onChanged: (v) => setState(() => _credits = v ?? _credits),
              ),
            ),
          ],
        ),
        Text(s.color),
        Wrap(
          spacing: Space.s8,
          children: [
            for (final hex in courseColors)
              GestureDetector(
                onTap: () => setState(() => _color = hex),
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: colorFromHex(hex),
                  child: _color == hex
                      ? const Icon(CupertinoIcons.checkmark, size: 18, color: Colors.white)
                      : null,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
