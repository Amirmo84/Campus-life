import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../data/database.dart';
import '../../../providers.dart';
import '../../widgets/forms.dart';

/// The categories allowed by DATABASE_SCHEMA.md §2.10, with their icons.
const eventCategories = <String, IconData>{
  'academic': CupertinoIcons.book,
  'workshop': CupertinoIcons.wrench,
  'seminar': CupertinoIcons.mic,
  'cultural': CupertinoIcons.music_note_2,
  'sports': CupertinoIcons.sportscourt,
  'personal': CupertinoIcons.person,
  'other': CupertinoIcons.calendar,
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
  late final _description = TextEditingController(
    text: widget.initial?.description,
  );

  /// The poster as edited in this form; until then the saved one is shown.
  bool _posterEdited = false;
  Uint8List? _poster;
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
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final db = ref.read(databaseProvider);
    final initial = widget.initial;
    final int id;
    if (initial == null) {
      id = await db.addEvent(
        EventsCompanion.insert(
          title: _title.text.trim(),
          category: _category,
          eventDate: _date,
          location: _location.text.trim(),
          hasReminder: Value(_reminder),
          organizer: Value(nullIfBlank(_organizer.text)),
          description: Value(nullIfBlank(_description.text)),
        ),
      );
    } else {
      id = initial.id;
      await db.updateEvent(
        initial.copyWith(
          title: _title.text.trim(),
          category: _category,
          eventDate: _date,
          location: _location.text.trim(),
          hasReminder: _reminder,
          organizer: Value(nullIfBlank(_organizer.text)),
          description: Value(nullIfBlank(_description.text)),
        ),
      );
    }
    if (_posterEdited) await db.setPoster(id, _poster);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final initial = widget.initial!;
    if (!await confirmDelete(context, initial.title)) return;
    await ref.read(databaseProvider).deleteEvent(initial.id);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickPoster() async {
    final s = S.of(context);
    try {
      final image = await ref.read(photoPickerProvider).pick();
      if (image == null || !mounted) return;
      setState(() {
        _posterEdited = true;
        _poster = image;
      });
    } on PlatformException {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.posterError)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final initial = widget.initial;
    final poster = _posterEdited || initial == null
        ? _poster
        : ref.watch(eventPosterProvider(initial.id)).value;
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
        TextFormField(
          controller: _description,
          minLines: 2,
          maxLines: 5,
          textInputAction: TextInputAction.newline,
          decoration: InputDecoration(
            labelText: '${s.description} (${s.optional})',
            hintText: s.eventDescriptionHint,
            alignLabelWithHint: true,
          ),
        ),
        if (poster == null)
          OutlinedButton.icon(
            onPressed: _pickPoster,
            icon: const Icon(CupertinoIcons.photo_on_rectangle),
            label: Text(s.addPoster),
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PosterImage(poster, height: 180),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    onPressed: _pickPoster,
                    icon: const Icon(CupertinoIcons.photo_on_rectangle),
                    label: Text(s.changePoster),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: scheme.error),
                    onPressed: () => setState(() {
                      _posterEdited = true;
                      _poster = null;
                    }),
                    icon: const Icon(CupertinoIcons.eye_slash),
                    label: Text(s.removePoster),
                  ),
                ],
              ),
            ],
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
            icon: const Icon(CupertinoIcons.trash),
            label: Text(s.delete),
          ),
      ],
    );
  }
}

/// A poster thumbnail; tapping it opens the full image (zoomable).
class PosterImage extends StatelessWidget {
  const PosterImage(this.bytes, {super.key, this.height, this.width});
  final Uint8List bytes;
  final double? height;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final side = width ?? height;
    return Semantics(
      image: true,
      label: S.of(context).poster,
      child: GestureDetector(
        onTap: () => showDialog<void>(
          context: context,
          barrierColor: Colors.black87,
          builder: (context) => GestureDetector(
            onTap: () => Navigator.pop(context),
            child: InteractiveViewer(
              maxScale: 4,
              child: Center(child: Image.memory(bytes, gaplessPlayback: true)),
            ),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            bytes,
            height: height,
            width: width,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            // Small thumbnails don't need the full image in memory.
            cacheWidth: side != null && side < 100
                ? (side * dpr).round()
                : null,
            errorBuilder: (_, _, _) => SizedBox(
              height: height,
              width: width,
              child: const Icon(CupertinoIcons.photo),
            ),
          ),
        ),
      ),
    );
  }
}
