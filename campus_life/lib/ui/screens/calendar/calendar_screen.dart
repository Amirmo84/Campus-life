import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/month_grid.dart';
import '../../../data/database.dart';
import '../../../domain/agenda.dart';
import '../../../providers.dart';
import '../../widgets/common.dart';
import '../../widgets/forms.dart';
import '../course_details/course_details_screen.dart';
import '../events/event_form_sheet.dart';
import '../events/events_screen.dart';
import '../../widgets/apple.dart';

/// Academic calendar (design SCR_05): Jalali month/week grid with activity
/// dots, filters, and the selected day's agenda.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  DateTime _selected = dateOnly(DateTime.now());

  /// Any date inside the month being shown.
  DateTime _focused = dateOnly(DateTime.now());
  bool _weekMode = false;
  AgendaFilter _filter = const AgendaFilter();

  void _select(DateTime day) => setState(() {
    _selected = dateOnly(day);
    _focused = _selected;
  });

  void _goToday() => _select(DateTime.now());

  void _step(int direction, MonthGrid grid) => setState(() {
    if (_weekMode) {
      _selected = DateTime(
        _selected.year,
        _selected.month,
        _selected.day + 7 * direction,
      );
      _focused = _selected;
    } else {
      _focused = grid.shift(direction).days.first;
    }
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final fa = s.isFa;

    final src = AgendaSource(
      semester: ref.watch(activeSemesterProvider).value,
      sessions: ref.watch(sessionsProvider).value ?? const [],
      assignments: ref.watch(assignmentsProvider).value ?? const [],
      phases: ref.watch(phasesProvider).value ?? const [],
      exams: ref.watch(examsProvider).value ?? const [],
      events: ref.watch(eventsProvider).value ?? const [],
    );
    final courses = ref.watch(coursesProvider).value ?? const [];
    final events = src.events;

    final firstDay = ref.watch(weekStartProvider).firstDay;
    final grid = MonthGrid.of(_focused, jalali: fa);
    final visibleDays = _weekMode
        ? MonthGrid.weekOf(_selected, firstDay)
        : grid.days;
    final markers = markersFor(visibleDays, src, filter: _filter);
    final agenda = agendaForDay(_selected, src, filter: _filter);

    return LargeTitlePage(
      title: s.calendarTitle,
      actions: [
        CircleGlyphButton(
          tooltip: s.today,
          icon: CupertinoIcons.calendar_today,
          onPressed: _goToday,
        ),
        CircleGlyphButton(
          tooltip: s.events,
          icon: CupertinoIcons.sparkles,
          onPressed: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const EventsScreen())),
        ),
      ],
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-event',
        onPressed: () =>
            showFormSheet(context, EventFormSheet(initialDate: _selected)),
        icon: const Icon(CupertinoIcons.add),
        label: Text(s.addEvent),
      ),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            Space.s16,
            Space.s8,
            Space.s16,
            bottomClearance(context),
          ),
          sliver: SliverList.list(
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(Space.s8),
                  child: Column(
                    children: [
                      _GridHeader(
                        title: _weekMode
                            ? _weekTitle(visibleDays, fa)
                            : grid.title,
                        weekMode: _weekMode,
                        onPrev: () => _step(-1, grid),
                        onNext: () => _step(1, grid),
                        onModeChanged: (week) => setState(() {
                          _weekMode = week;
                          _focused = _selected;
                        }),
                      ),
                      const SizedBox(height: Space.s4),
                      _DayGrid(
                        days: visibleDays,
                        leadingBlanks: _weekMode
                            ? 0
                            : grid.leadingBlanks(firstDay),
                        firstDay: firstDay,
                        labelOf: grid.dayLabel,
                        selected: _selected,
                        markers: markers,
                        onSelect: _select,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Space.s12),
              _Filters(
                filter: _filter,
                courses: courses,
                onChanged: (f) => setState(() => _filter = f),
              ),
              SectionHeader(s.agendaFor(Dates.fullDate(_selected, fa))),
              if (agenda.isEmpty)
                EmptyHint(s.nothingOnDay, icon: CupertinoIcons.calendar)
              else
                for (final item in agenda)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Space.s8),
                    child: _AgendaTile(
                      item: item,
                      onTap: () => _open(item, events),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  String _weekTitle(List<DateTime> week, bool fa) =>
      '${Dates.dayMonth(week.first, fa)} – ${Dates.dayMonth(week.last, fa)}';

  /// Opens the item's details: the course tab it belongs to, or the event.
  void _open(AgendaItem item, List<Event> events) {
    final course = item.course;
    switch (item.kind) {
      case AgendaKind.event:
        final event = events.where((e) => e.id == item.refId).firstOrNull;
        if (event != null) {
          showFormSheet(context, EventFormSheet(initial: event));
        }
      case AgendaKind.classSession:
        CourseDetailsScreen.open(context, course!.id);
      case AgendaKind.assignment:
        CourseDetailsScreen.open(
          context,
          course!.id,
          tab: CourseDetailsScreen.assignmentsTab,
        );
      case AgendaKind.phase:
        CourseDetailsScreen.open(
          context,
          course!.id,
          tab: CourseDetailsScreen.projectsTab,
        );
      case AgendaKind.exam:
        CourseDetailsScreen.open(
          context,
          course!.id,
          tab: CourseDetailsScreen.examsTab,
        );
    }
  }
}

/// Color for an activity kind (classes use their course color).
Color kindColor(BuildContext context, AgendaKind kind, [Course? course]) {
  final scheme = Theme.of(context).colorScheme;
  return switch (kind) {
    AgendaKind.classSession =>
      course == null ? scheme.primary : colorFromHex(course.colorHex),
    AgendaKind.assignment => context.appColors.warning,
    AgendaKind.phase => scheme.secondary,
    AgendaKind.exam => scheme.tertiary,
    AgendaKind.event => scheme.primary,
  };
}

String kindLabel(S s, AgendaKind kind) => switch (kind) {
  AgendaKind.classSession => s.kindClass,
  AgendaKind.assignment => s.kindAssignment,
  AgendaKind.phase => s.kindPhase,
  AgendaKind.exam => s.kindExam,
  AgendaKind.event => s.kindEvent,
};

class _GridHeader extends StatelessWidget {
  const _GridHeader({
    required this.title,
    required this.weekMode,
    required this.onPrev,
    required this.onNext,
    required this.onModeChanged,
  });
  final String title;
  final bool weekMode;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final ValueChanged<bool> onModeChanged;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Row(
      children: [
        // chevron_left/right mirror automatically in RTL.
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.chevron_left_rounded),
          onPressed: onPrev,
        ),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.chevron_right_rounded),
          onPressed: onNext,
        ),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          segments: [
            ButtonSegment(value: false, label: Text(s.monthView)),
            ButtonSegment(value: true, label: Text(s.weekView)),
          ],
          selected: {weekMode},
          onSelectionChanged: (v) => onModeChanged(v.first),
        ),
      ],
    );
  }
}

class _DayGrid extends StatelessWidget {
  const _DayGrid({
    required this.days,
    required this.leadingBlanks,
    required this.firstDay,
    required this.labelOf,
    required this.selected,
    required this.markers,
    required this.onSelect,
  });
  final List<DateTime> days;
  final int leadingBlanks;
  final int firstDay;
  final String Function(DateTime) labelOf;
  final DateTime selected;
  final Map<DateTime, Set<AgendaKind>> markers;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final fa = S.of(context).isFa;
    final scheme = Theme.of(context).colorScheme;
    final today = dateOnly(DateTime.now());
    final cells = <DateTime?>[
      for (var i = 0; i < leadingBlanks; i++) null,
      ...days,
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    Widget cell(DateTime? day) {
      if (day == null) return const SizedBox(height: 44);
      final isSelected = sameDay(day, selected);
      final isToday = sameDay(day, today);
      final kinds = AgendaKind.values
          .where((k) => markers[dateOnly(day)]?.contains(k) ?? false)
          .toList();
      return Padding(
        padding: const EdgeInsets.all(2),
        child: Material(
          color: isSelected ? scheme.primary : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.md),
            side: isToday && !isSelected
                ? BorderSide(color: scheme.primary, width: 1.5)
                : BorderSide.none,
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(Radii.md),
            onTap: () => onSelect(day),
            child: SizedBox(
              height: 40,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    labelOf(day),
                    style: TextStyle(
                      fontWeight: isToday || isSelected
                          ? FontWeight.w800
                          : FontWeight.w500,
                      color: isSelected ? scheme.onPrimary : scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 3),
                  SizedBox(
                    height: 5,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final k in kinds)
                          Container(
                            width: 5,
                            height: 5,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isSelected
                                  ? scheme.onPrimary
                                  : kindColor(context, k),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            for (final h in MonthGrid.weekdayHeaders(fa, firstDay))
              Expanded(
                child: Center(
                  child: Text(
                    h,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: Space.s4),
        for (var r = 0; r < cells.length; r += 7)
          Row(
            children: [
              for (final day in cells.sublist(r, r + 7))
                Expanded(child: cell(day)),
            ],
          ),
      ],
    );
  }
}

class _Filters extends StatelessWidget {
  const _Filters({
    required this.filter,
    required this.courses,
    required this.onChanged,
  });
  final AgendaFilter filter;
  final List<Course> courses;
  final ValueChanged<AgendaFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final selectedCourse = courses
        .where((c) => c.id == filter.courseId)
        .firstOrNull;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          // Course filter
          PopupMenuButton<int?>(
            initialValue: filter.courseId,
            onSelected: (id) => onChanged(filter.copyWith(courseId: () => id)),
            itemBuilder: (_) => [
              PopupMenuItem(value: null, child: Text(s.allCourses)),
              for (final c in courses)
                PopupMenuItem(value: c.id, child: Text(c.title)),
            ],
            child: Chip(
              avatar: const Icon(CupertinoIcons.line_horizontal_3_decrease, size: 18),
              label: Text(selectedCourse?.title ?? s.allCourses),
              deleteIcon: selectedCourse == null
                  ? null
                  : const Icon(Icons.close_rounded, size: 16),
              onDeleted: selectedCourse == null
                  ? null
                  : () => onChanged(filter.copyWith(courseId: () => null)),
            ),
          ),
          const SizedBox(width: Space.s8),
          // Type filters
          for (final k in AgendaKind.values) ...[
            FilterChip(
              avatar: CircleAvatar(
                radius: 5,
                backgroundColor: kindColor(context, k),
              ),
              label: Text(kindLabel(s, k)),
              selected: filter.kinds.contains(k),
              showCheckmark: false,
              onSelected: (on) => onChanged(
                filter.copyWith(
                  kinds: on
                      ? {...filter.kinds, k}
                      : ({...filter.kinds}..remove(k)),
                ),
              ),
            ),
            const SizedBox(width: Space.s4),
          ],
        ],
      ),
    );
  }
}

class _AgendaTile extends StatelessWidget {
  const _AgendaTile({required this.item, required this.onTap});
  final AgendaItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final fa = s.isFa;
    final scheme = Theme.of(context).colorScheme;
    final color = kindColor(context, item.kind, item.course);
    return Opacity(
      opacity: item.done ? 0.55 : 1,
      child: AccentCard(
        accent: color,
        onTap: onTap,
        child: Row(
          children: [
            SizedBox(
              width: 48,
              child: Text(
                Dates.time(item.time, fa),
                style: TextStyle(color: color, fontWeight: FontWeight.w700),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      decoration: item.done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  if (item.subtitle != null)
                    Text(
                      Dates.digits(item.subtitle!, fa),
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: Space.s8),
            if (item.status != null)
              StatusChip(item.status!)
            else
              Text(
                kindLabel(s, item.kind),
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
