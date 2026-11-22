import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/dates.dart';
import '../../providers.dart';

/// Bottom sheet that starts a new semester (archiving the current one, if any).
Future<void> showSemesterSheet(BuildContext context) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  builder: (_) => const _SemesterSheet(),
);

class _SemesterSheet extends ConsumerStatefulWidget {
  const _SemesterSheet();

  @override
  ConsumerState<_SemesterSheet> createState() => _SemesterSheetState();
}

class _SemesterSheetState extends ConsumerState<_SemesterSheet> {
  final _title = TextEditingController();
  late DateTime _start = DateTime.now();
  late DateTime _end = _start.add(const Duration(days: 120));

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pick(bool start) async {
    // TODO: swap for a Jalali date picker (persian_datetime_picker).
    final picked = await showDatePicker(
      context: context,
      initialDate: start ? _start : _end,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (picked != null) setState(() => start ? _start = picked : _end = picked);
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) return;
    await ref
        .read(databaseProvider)
        .startNewSemester(title: _title.text.trim(), start: _start, end: _end);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Space.s16,
        0,
        Space.s16,
        MediaQuery.viewInsetsOf(context).bottom + Space.s24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.createSemester,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: Space.s16),
          TextField(
            controller: _title,
            autofocus: true,
            decoration: InputDecoration(
              labelText: s.semesterTitle,
              hintText: s.semesterTitleHint,
            ),
          ),
          const SizedBox(height: Space.s12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _pick(true),
                  child: Text(
                    '${s.startDate}: ${Dates.dayMonth(_start, s.isFa)}',
                  ),
                ),
              ),
              const SizedBox(width: Space.s8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _pick(false),
                  child: Text('${s.endDate}: ${Dates.dayMonth(_end, s.isFa)}'),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s20),
          FilledButton(onPressed: _save, child: Text(s.save)),
        ],
      ),
    );
  }
}
