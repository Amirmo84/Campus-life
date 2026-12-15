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

class ProjectsTab extends ConsumerWidget {
  const ProjectsTab({super.key, required this.course});
  final Course course;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final list = ref.watch(courseProjectsProvider(course.id)).value ?? const [];

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-project',
        onPressed: () =>
            showFormSheet(context, ProjectFormSheet(courseId: course.id)),
        icon: const Icon(CupertinoIcons.add),
        label: Text(s.addProject),
      ),
      body: list.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(Space.s16),
                child: EmptyHint(
                  s.noProjects,
                  icon: CupertinoIcons.square_stack_3d_down_right,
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
              itemBuilder: (_, i) =>
                  _ProjectCard(view: list[i], accent: course.colorHex),
            ),
    );
  }
}

class _ProjectCard extends ConsumerWidget {
  const _ProjectCard({required this.view, required this.accent});
  final ProjectView view;
  final String accent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final fa = s.isFa;
    final scheme = Theme.of(context).colorScheme;
    final p = view.project;
    final total = view.phases.length;

    return AccentCard(
      accent: colorFromHex(accent),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  p.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'edit') {
                    await showFormSheet(
                      context,
                      ProjectFormSheet(courseId: p.courseId, initial: p),
                    );
                  } else if (v == 'delete' &&
                      await confirmDelete(context, p.title)) {
                    await ref.read(databaseProvider).deleteProject(p.id);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'edit', child: Text(s.edit)),
                  PopupMenuItem(value: 'delete', child: Text(s.delete)),
                ],
              ),
            ],
          ),
          if (p.description != null)
            Text(
              p.description!,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          if (total > 0) ...[
            const SizedBox(height: Space.s12),
            Text(
              Dates.digits(s.phasesProgress(view.phasesDone, total), fa),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: Space.s4),
            LinearProgressIndicator(
              value: view.phasesDone / total,
              borderRadius: BorderRadius.circular(Radii.full),
            ),
          ],
          const SizedBox(height: Space.s8),
          if (view.phases.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.s8),
              child: Text(
                s.noPhases,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          for (final phase in view.phases)
            _PhaseTile(
              view: phase,
              isCurrent: identical(phase, view.currentPhase),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () =>
                  showFormSheet(context, PhaseFormSheet(projectId: p.id)),
              icon: const Icon(CupertinoIcons.add),
              label: Text(s.addPhase),
            ),
          ),
        ],
      ),
    );
  }
}

/// A phase: completion checkbox, deadline, and an expandable task list.
class _PhaseTile extends ConsumerStatefulWidget {
  const _PhaseTile({required this.view, required this.isCurrent});
  final PhaseView view;
  final bool isCurrent;

  @override
  ConsumerState<_PhaseTile> createState() => _PhaseTileState();
}

class _PhaseTileState extends ConsumerState<_PhaseTile> {
  final _newTask = TextEditingController();

  @override
  void dispose() {
    _newTask.dispose();
    super.dispose();
  }

  Future<void> _addTask() async {
    final text = _newTask.text.trim();
    if (text.isEmpty) return;
    _newTask.clear();
    await ref.read(databaseProvider).addTask(widget.view.phase.id, text);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final fa = s.isFa;
    final scheme = Theme.of(context).colorScheme;
    final colors = context.appColors;
    final db = ref.read(databaseProvider);
    final phase = widget.view.phase;
    final tasks = widget.view.tasks;
    final overdue =
        !phase.isCompleted && DateTime.now().isAfter(phase.deadline);

    // A Material (not a colored Container) so the tile's ink ripples show.
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s8),
      child: Material(
        color: widget.isCurrent
            ? scheme.primaryContainer.withValues(alpha: 0.5)
            : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(Radii.md),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          // Remove ExpansionTile's default divider lines.
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: widget.isCurrent,
            tilePadding: const EdgeInsetsDirectional.only(start: 4, end: 8),
            childrenPadding: const EdgeInsetsDirectional.only(
              start: 12,
              end: 8,
              bottom: 8,
            ),
            leading: Checkbox(
              value: phase.isCompleted,
              onChanged: (v) => db.setPhaseCompleted(phase.id, v ?? false),
            ),
            title: Text(
              '${Dates.digits(s.phaseN(phase.phaseNumber), fa)}: ${phase.title}',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                decoration: phase.isCompleted
                    ? TextDecoration.lineThrough
                    : null,
              ),
            ),
            subtitle: Text(
              [
                Dates.dayMonthTime(phase.deadline, fa),
                if (tasks.isNotEmpty)
                  Dates.digits(
                    s.tasksProgress(widget.view.tasksDone, tasks.length),
                    fa,
                  ),
              ].join(' • '),
              style: TextStyle(
                color: overdue ? colors.overdueFg : scheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            children: [
              if (phase.description != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 4,
                      bottom: Space.s8,
                    ),
                    child: Text(phase.description!),
                  ),
                ),
              for (final t in tasks)
                Row(
                  children: [
                    Checkbox(
                      value: t.isCompleted,
                      onChanged: (v) => db.setTaskCompleted(t.id, v ?? false),
                    ),
                    Expanded(
                      child: Text(
                        t.title,
                        style: TextStyle(
                          color: t.isCompleted ? scheme.onSurfaceVariant : null,
                          decoration: t.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      onPressed: () => db.deleteTask(t.id),
                    ),
                  ],
                ),
              TextField(
                controller: _newTask,
                onSubmitted: (_) => _addTask(),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: s.addTask,
                  prefixIcon: const Icon(CupertinoIcons.add, size: 20),
                  suffixIcon: IconButton(
                    icon: const Icon(CupertinoIcons.return_icon, size: 20),
                    onPressed: _addTask,
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => showFormSheet(
                      context,
                      PhaseFormSheet(
                        projectId: phase.projectId,
                        initial: phase,
                      ),
                    ),
                    child: Text(s.edit),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: scheme.error),
                    onPressed: () async {
                      if (await confirmDelete(context, phase.title)) {
                        await db.deletePhase(phase.id);
                      }
                    },
                    child: Text(s.delete),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ProjectFormSheet extends ConsumerStatefulWidget {
  const ProjectFormSheet({super.key, required this.courseId, this.initial});
  final int courseId;
  final Project? initial;

  @override
  ConsumerState<ProjectFormSheet> createState() => _ProjectFormSheetState();
}

class _ProjectFormSheetState extends ConsumerState<ProjectFormSheet> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _description = TextEditingController(
    text: widget.initial?.description,
  );

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final db = ref.read(databaseProvider);
    final title = _title.text.trim();
    final description = nullIfBlank(_description.text);
    if (widget.initial == null) {
      await db.addProject(
        courseId: widget.courseId,
        title: title,
        description: description,
      );
    } else {
      await db.updateProject(
        widget.initial!.id,
        title: title,
        description: description,
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return FormSheet(
      formKey: _form,
      title: widget.initial == null ? s.addProject : s.editProject,
      submitLabel: s.save,
      onSubmit: _save,
      children: [
        TextFormField(
          controller: _title,
          autofocus: widget.initial == null,
          validator: (v) => requiredValidator(context, v),
          decoration: InputDecoration(labelText: s.projectTitle),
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

class PhaseFormSheet extends ConsumerStatefulWidget {
  const PhaseFormSheet({super.key, required this.projectId, this.initial});
  final int projectId;
  final ProjectPhase? initial;

  @override
  ConsumerState<PhaseFormSheet> createState() => _PhaseFormSheetState();
}

class _PhaseFormSheetState extends ConsumerState<PhaseFormSheet> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _description = TextEditingController(
    text: widget.initial?.description,
  );
  late DateTime _deadline =
      widget.initial?.deadline ?? DateTime.now().add(const Duration(days: 14));

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final db = ref.read(databaseProvider);
    if (widget.initial == null) {
      await db.addPhase(
        projectId: widget.projectId,
        title: _title.text.trim(),
        deadline: _deadline,
        description: nullIfBlank(_description.text),
      );
    } else {
      await db.updatePhase(
        widget.initial!.id,
        title: _title.text.trim(),
        deadline: _deadline,
        description: nullIfBlank(_description.text),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return FormSheet(
      formKey: _form,
      title: widget.initial == null ? s.addPhase : s.editPhase,
      submitLabel: s.save,
      onSubmit: _save,
      children: [
        TextFormField(
          controller: _title,
          autofocus: widget.initial == null,
          validator: (v) => requiredValidator(context, v),
          decoration: InputDecoration(labelText: s.phaseTitle),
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
      ],
    );
  }
}
