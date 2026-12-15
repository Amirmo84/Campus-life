import 'package:drift/drift.dart' show Value;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../data/database.dart';
import '../../../domain/assignment_status.dart';
import '../../../providers.dart';
import '../../widgets/common.dart';
import '../../widgets/forms.dart';
import '../../widgets/apple.dart';

class AssignmentsTab extends ConsumerWidget {
  const AssignmentsTab({super.key, required this.course});
  final Course course;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final list =
        ref.watch(courseAssignmentsProvider(course.id)).value ?? const [];

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-assignment',
        onPressed: () =>
            showFormSheet(context, AssignmentFormSheet(courseId: course.id)),
        icon: const Icon(CupertinoIcons.add),
        label: Text(s.addAssignment),
      ),
      body: list.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(Space.s16),
                child: EmptyHint(
                  s.noAssignments,
                  icon: CupertinoIcons.doc_text,
                ),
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
              itemBuilder: (_, i) => AssignmentCard(view: list[i]),
            ),
    );
  }
}

/// One assignment with its dates, checklist and actions (design SCR_03).
class AssignmentCard extends ConsumerStatefulWidget {
  const AssignmentCard({super.key, required this.view});
  final AssignmentView view;

  @override
  ConsumerState<AssignmentCard> createState() => _AssignmentCardState();
}

class _AssignmentCardState extends ConsumerState<AssignmentCard> {
  final _newItem = TextEditingController();

  @override
  void dispose() {
    _newItem.dispose();
    super.dispose();
  }

  Future<void> _addItem() async {
    final text = _newItem.text.trim();
    if (text.isEmpty) return;
    _newItem.clear();
    await ref
        .read(databaseProvider)
        .addChecklistItem(widget.view.assignment.id, text);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final fa = s.isFa;
    final theme = Theme.of(context);
    final colors = context.appColors;
    final db = ref.read(databaseProvider);

    final view = widget.view;
    final a = view.assignment;
    final status = view.statusAt(DateTime.now());
    final items = ref.watch(checklistProvider(a.id)).value ?? const [];
    final done = items.where((i) => i.isDone).length;

    return AccentCard(
      accent: colorFromHex(view.course.colorHex),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title row
          Row(
            children: [
              Expanded(
                child: Text(
                  a.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    decoration: a.isCompleted
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
              ),
              StatusChip(status),
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                onSelected: (v) async {
                  if (v == 'edit') {
                    await showFormSheet(
                      context,
                      AssignmentFormSheet(courseId: a.courseId, initial: a),
                    );
                  } else if (v == 'delete' &&
                      await confirmDelete(context, a.title)) {
                    await db.deleteAssignment(a.id);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'edit', child: Text(s.edit)),
                  PopupMenuItem(value: 'delete', child: Text(s.delete)),
                ],
              ),
            ],
          ),

          // Deadlines: extended one highlighted, original kept visible
          if (a.extendedDeadline != null) ...[
            Text(
              s.extendedUntil(Dates.dayMonthTime(a.extendedDeadline!, fa)),
              style: TextStyle(
                color: colors.extendedFg,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              s.officialDeadline(Dates.dayMonth(a.originalDeadline, fa)),
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
            if (a.extensionReason != null)
              Text(
                '${s.extensionReason}: ${a.extensionReason}',
                style: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            _ExtensionHistoryLink(assignment: a),
          ] else
            Text(
              '${s.deadline}: ${Dates.dayMonthTime(a.originalDeadline, fa)}',
              style: TextStyle(
                color: status == AssignmentStatus.overdue
                    ? colors.overdueFg
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          if (a.description != null) ...[
            const SizedBox(height: Space.s8),
            Text(a.description!),
          ],

          // Checklist (hidden once completed, to keep the list compact)
          if (!a.isCompleted) ...[
            const SizedBox(height: Space.s12),
            if (items.isNotEmpty) ...[
              Text(
                Dates.digits(s.checklistHeader(done, items.length), fa),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: Space.s4),
              LinearProgressIndicator(
                value: done / items.length,
                borderRadius: BorderRadius.circular(Radii.full),
              ),
              for (final item in items)
                _ChecklistRow(
                  item: item,
                  onChanged: (v) => db.setChecklistDone(item.id, v),
                  onDelete: () => db.deleteChecklistItem(item.id),
                ),
            ],
            TextField(
              controller: _newItem,
              onSubmitted: (_) => _addItem(),
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                isDense: true,
                hintText: s.addChecklistItem,
                prefixIcon: const Icon(CupertinoIcons.add, size: 20),
                suffixIcon: IconButton(
                  icon: const Icon(CupertinoIcons.return_icon, size: 20),
                  onPressed: _addItem,
                ),
              ),
            ),
          ],

          // Actions
          const SizedBox(height: Space.s12),
          // Wraps onto two lines with large text instead of overflowing.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: Space.s8,
            runSpacing: Space.s8,
            children: [
              if (!a.isCompleted)
                OutlinedButton.icon(
                  onPressed: () => showFormSheet(
                    context,
                    ExtendDeadlineSheet(assignment: a),
                  ),
                  icon: const Icon(CupertinoIcons.calendar_badge_plus, size: 18),
                  label: Text(s.extendDeadline),
                ),
              FilledButton.tonalIcon(
                onPressed: () =>
                    db.setAssignmentCompleted(a.id, !a.isCompleted),
                icon: Icon(
                  a.isCompleted ? CupertinoIcons.arrow_uturn_left : CupertinoIcons.checkmark,
                  size: 18,
                ),
                label: Text(a.isCompleted ? s.reopen : s.markComplete),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChecklistRow extends StatelessWidget {
  const _ChecklistRow({
    required this.item,
    required this.onChanged,
    required this.onDelete,
  });
  final ChecklistItem item;
  final ValueChanged<bool> onChanged;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      children: [
        Checkbox(value: item.isDone, onChanged: (v) => onChanged(v ?? false)),
        Expanded(
          child: GestureDetector(
            onTap: () => onChanged(!item.isDone),
            child: Text(
              item.title,
              style: TextStyle(
                color: item.isDone ? muted : null,
                decoration: item.isDone ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: Icon(Icons.close_rounded, size: 18, color: muted),
          onPressed: onDelete,
        ),
      ],
    );
  }
}

/// Add an assignment to [courseId], or edit [initial].
class AssignmentFormSheet extends ConsumerStatefulWidget {
  const AssignmentFormSheet({super.key, required this.courseId, this.initial});
  final int courseId;
  final Assignment? initial;

  @override
  ConsumerState<AssignmentFormSheet> createState() =>
      _AssignmentFormSheetState();
}

class _AssignmentFormSheetState extends ConsumerState<AssignmentFormSheet> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _description = TextEditingController(
    text: widget.initial?.description,
  );
  final _checklist = TextEditingController();
  late DateTime _deadline = widget.initial?.originalDeadline ?? _defaultDue();

  /// One week from now at 23:59 — a typical homework due time.
  static DateTime _defaultDue() {
    final d = DateTime.now().add(const Duration(days: 7));
    return DateTime(d.year, d.month, d.day, 23, 59);
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _checklist.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final db = ref.read(databaseProvider);
    final initial = widget.initial;
    if (initial == null) {
      await db.addAssignment(
        AssignmentsCompanion.insert(
          courseId: widget.courseId,
          title: _title.text.trim(),
          description: Value(nullIfBlank(_description.text)),
          originalDeadline: _deadline,
          createdAt: DateTime.now(),
        ),
        checklist: _checklist.text
            .split('\n')
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty)
            .toList(),
      );
    } else {
      await db.updateAssignment(
        initial.id,
        title: _title.text.trim(),
        description: nullIfBlank(_description.text),
        originalDeadline: _deadline,
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return FormSheet(
      formKey: _form,
      title: widget.initial == null ? s.addAssignment : s.editAssignment,
      submitLabel: s.save,
      onSubmit: _save,
      children: [
        TextFormField(
          controller: _title,
          autofocus: widget.initial == null,
          validator: (v) => requiredValidator(context, v),
          decoration: InputDecoration(
            labelText: s.assignmentTitle,
            hintText: s.assignmentTitleHint,
          ),
        ),
        DateTimeField(
          label: s.deadline,
          value: _deadline,
          onChanged: (d) => setState(() => _deadline = d),
        ),
        TextFormField(
          controller: _description,
          minLines: 1,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: '${s.description} (${s.optional})',
          ),
        ),
        if (widget.initial == null)
          TextFormField(
            controller: _checklist,
            minLines: 3,
            maxLines: 8,
            decoration: InputDecoration(
              labelText: s.addChecklistItem,
              hintText: s.checklistInitialHint,
              alignLabelWithHint: true,
            ),
          ),
      ],
    );
  }
}

/// Extend-deadline sheet (design SCR_Sup_04). Keeps the original deadline.
class ExtendDeadlineSheet extends ConsumerStatefulWidget {
  const ExtendDeadlineSheet({super.key, required this.assignment});
  final Assignment assignment;

  @override
  ConsumerState<ExtendDeadlineSheet> createState() =>
      _ExtendDeadlineSheetState();
}

class _ExtendDeadlineSheetState extends ConsumerState<ExtendDeadlineSheet> {
  // Every save adds a new extension to the history, so start from the
  // deadline in force now, with an empty reason.
  final _reason = TextEditingController();
  late DateTime _newDeadline =
      (widget.assignment.extendedDeadline ?? widget.assignment.originalDeadline)
          .add(const Duration(days: 3));
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = S.of(context);
    if (!_newDeadline.isAfter(widget.assignment.originalDeadline)) {
      setState(() => _error = s.newDeadlineMustBeLater);
      return;
    }
    await ref
        .read(databaseProvider)
        .extendDeadline(
          widget.assignment.id,
          _newDeadline,
          nullIfBlank(_reason.text),
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final fa = s.isFa;
    final a = widget.assignment;
    return FormSheet(
      title: s.extendDeadlineTitle,
      subtitle: a.title,
      submitLabel: s.submitExtension,
      onSubmit: _save,
      children: [
        Text(
          s.originalDeadline(Dates.dayMonthTime(a.originalDeadline, fa)),
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        DateTimeField(
          label: s.newDeadlineLabel,
          value: _newDeadline,
          onChanged: (d) => setState(() {
            _newDeadline = d;
            _error = null;
          }),
        ),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        TextField(
          controller: _reason,
          minLines: 1,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: '${s.extensionReason} (${s.optional})',
            hintText: s.extensionReasonHint,
          ),
        ),
      ],
    );
  }
}

/// "Extension history (n)": every extension of an assignment, oldest first
/// (Product Overview §9.2).
class _ExtensionHistoryLink extends ConsumerWidget {
  const _ExtensionHistoryLink({required this.assignment});
  final Assignment assignment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final history =
        ref.watch(extensionsProvider(assignment.id)).value ?? const [];
    if (history.isEmpty) return const SizedBox.shrink();
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        style: TextButton.styleFrom(
          padding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
          foregroundColor: context.appColors.extendedFg,
        ),
        onPressed: () => showAppSheet<void>(
          context,
          (_) =>
              ExtensionHistorySheet(assignment: assignment, history: history),
        ),
        icon: const Icon(CupertinoIcons.arrow_counterclockwise, size: 18),
        label: Text(Dates.digits(s.extensionHistory(history.length), s.isFa)),
      ),
    );
  }
}

class ExtensionHistorySheet extends StatelessWidget {
  const ExtensionHistorySheet({
    super.key,
    required this.assignment,
    required this.history,
  });
  final Assignment assignment;
  final List<DeadlineExtension> history;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final fa = s.isFa;
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    final colors = context.appColors;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.5,
      maxChildSize: 0.9,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(Space.s24, 0, Space.s24, Space.s24),
        children: [
          Text(
            s.extensionHistoryTitle,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(assignment.title, style: muted),
          const SizedBox(height: Space.s12),
          Text(
            s.officialDeadline(
              Dates.dayMonthTime(assignment.originalDeadline, fa),
            ),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          for (final (i, e) in history.indexed)
            Padding(
              padding: const EdgeInsets.only(top: Space.s12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: colors.extendedBg,
                    foregroundColor: colors.extendedFg,
                    child: Text(
                      Dates.digits(i + 1, fa),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.extensionFromTo(
                            Dates.dayMonthTime(e.previousDeadline, fa),
                            Dates.dayMonthTime(e.newDeadline, fa),
                          ),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: colors.extendedFg,
                          ),
                        ),
                        Text(e.reason ?? s.noReasonGiven),
                        Text(
                          s.recordedOn(Dates.dayMonthYear(e.createdAt, fa)),
                          style: muted.copyWith(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
