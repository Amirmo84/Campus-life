import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../data/database.dart';
import '../../../providers.dart';
import '../../widgets/forms.dart';

/// The categories allowed by DATABASE_SCHEMA.md §2.10, with their icons.
const eventCategories = <String, IconData>{
  'academic': Icons.school_outlined,
  'workshop': Icons.build_outlined,
  'seminar': Icons.record_voice_over_outlined,
  'cultural': Icons.theater_comedy_outlined,
  'sports': Icons.sports_soccer_outlined,
  'personal': Icons.person_outline_rounded,
  'other': Icons.event_outlined,
};

/// Add an event (optionally pre-dated to [initialDate]), or edit/delete
/// [initial].
class EventFormSheet extends ConsumerStatefulWidget {
  const EventFormSheet({super.key, this.initial, this.initialDate});
  final Event? initial;
  final DateTime? initialDate;

  @override
  ConsumerState<EventFormSheet> createState() => _EventFormSheetState();
}

class _EventFormSheetState extends ConsumerState<EventFormSheet> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _location = TextEditingController(text: widget.initial?.location);
  late final _organizer = TextEditingController(
    text: widget.initial?.organizer,
  );
  late String _category = widget.initial?.category ?? 'academic';
  late bool _reminder = widget.initial?.hasReminder ?? true;
  late DateTime _date = widget.initial?.eventDate ?? _defaultDate();

  /// The chosen calendar day at 10:00 (or tomorrow at 10:00).
  DateTime _defaultDate() {
    final d = widget.initialDate ?? DateTime.now().add(const Duration(days: 1));
    return DateTime(d.year, d.month, d.day, 10);
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _organizer.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final db = ref.read(databaseProvider);
    final initial = widget.initial;
    if (initial == null) {
      await db.addEvent(
        EventsCompanion.insert(
          title: _title.text.trim(),
          category: _category,
          eventDate: _date,
          location: _location.text.trim(),
          hasReminder: Value(_reminder),
          organizer: Value(nullIfBlank(_organizer.text)),
        ),
      );
    } else {
      await db.updateEvent(
        initial.copyWith(
          title: _title.text.trim(),
          category: _category,
          eventDate: _date,
          location: _location.text.trim(),
          hasReminder: _reminder,
          organizer: Value(nullIfBlank(_organizer.text)),
        ),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final initial = widget.initial!;
    if (!await confirmDelete(context, initial.title)) return;
    await ref.read(databaseProvider).deleteEvent(initial.id);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    return FormSheet(
      formKey: _form,
      title: widget.initial == null ? s.addEvent : s.editEvent,
      submitLabel: s.save,
      onSubmit: _save,
      children: [
        TextFormField(
          controller: _title,
          autofocus: widget.initial == null,
          validator: (v) => requiredValidator(context, v),
          decoration: InputDecoration(
            labelText: s.eventTitle,
            hintText: s.eventTitleHint,
          ),
        ),
        DropdownButtonFormField<String>(
          initialValue: _category,
          isExpanded: true,
          decoration: InputDecoration(labelText: s.category),
          items: [
            for (final MapEntry(key: c, value: icon) in eventCategories.entries)
              DropdownMenuItem(
                value: c,
                child: Row(
                  children: [
                    Icon(icon, size: 20),
                    const SizedBox(width: 8),
                    Text(s.eventCategory(c)),
                  ],
                ),
              ),
          ],
          onChanged: (v) => setState(() => _category = v ?? _category),
        ),
        DateTimeField(
          label: s.examDate,
          value: _date,
          onChanged: (d) => setState(() => _date = d),
        ),
        TextFormField(
          controller: _location,
          validator: (v) => requiredValidator(context, v),
          decoration: InputDecoration(labelText: s.location),
        ),
        TextFormField(
          controller: _organizer,
          decoration: InputDecoration(
            labelText: '${s.organizer} (${s.optional})',
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(s.reminder),
          subtitle: Text(s.reminderHint),
          value: _reminder,
          onChanged: (v) => setState(() => _reminder = v),
        ),
        if (widget.initial != null)
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: scheme.error),
            onPressed: _delete,
            icon: const Icon(Icons.delete_outline_rounded),
            label: Text(s.delete),
          ),
      ],
    );
  }
}
