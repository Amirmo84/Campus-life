import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/month_grid.dart';
import '../../../data/database.dart';
import '../../../domain/timetable.dart';
import '../../../providers.dart';
import '../../widgets/common.dart';
import '../../widgets/forms.dart';
import 'session_form_sheet.dart';

/// Weekly timetable (design SCR_04): day chips Saturday→Friday, the selected
/// day's sessions in time order, and a "now" line on today's page.
class TimetableScreen extends ConsumerStatefulWidget {
  const TimetableScreen({super.key});

  @override
  ConsumerState<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends ConsumerState<TimetableScreen> {
  late int _day = Dates.persianWeekday(DateTime.now()); // 1..7

  /// Days in display order (the week-start setting); page i shows
  /// `_order[i]`.
  late List<int> _order = Dates.weekOrder(ref.read(weekStartProvider).firstDay);
  late final _pages = PageController(initialPage: _order.indexOf(_day));
  DateTime _now = DateTime.now();
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    // Keep the "now" line and "in progress" badges current.
    _clock = Timer.periodic(
      const Duration(minutes: 1),
      (_) => setState(() => _now = DateTime.now()),
    );
  }

  @override
  void dispose() {
    _clock?.cancel();
    _pages.dispose();
    super.dispose();
  }

  /// True while a tap-triggered slide is running, so page-change events from
  /// the slide don't move the chip highlight.
  bool _animating = false;

  /// Identifies the latest tap, so a slide interrupted by a newer tap doesn't
  /// clear [_animating] while the newer slide is still running.
  int _navToken = 0;

  /// Every tap shows the same one-page slide, however far the target is:
  /// for distant days we first jump (invisibly) to the target's neighbour on
  /// the side we're coming from, then slide one page. Only two pages are
  /// built, and the direction stays correct.
  Future<void> _selectDay(int day) async {
    if (day == _day) return;
    final from = _order.indexOf(_day);
    final target = _order.indexOf(day); // page index
    final token = ++_navToken;
    setState(() => _day = day);
    _animating = true;
    if ((target - from).abs() > 1) {
      _pages.jumpToPage(target > from ? target - 1 : target + 1);
    }
    await _pages.animateToPage(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
    if (token == _navToken) _animating = false;
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final semester = ref.watch(activeSemesterProvider).value;
    final sessions = ref.watch(sessionsProvider).value ?? const [];
    final clashes = clashingIds([for (final x in sessions) x.session.slot]);
    final today = Dates.persianWeekday(_now);
    final firstDay = ref.watch(weekStartProvider).firstDay;
    final order = Dates.weekOrder(firstDay);
    if (order.first != _order.first) {
      // The week start changed: keep the same day selected.
      _order = order;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pages.hasClients) _pages.jumpToPage(_order.indexOf(_day));
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.timetableTitle),
            if (semester != null)
              Text(
                semester.title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: semester == null
          ? null
          : FloatingActionButton.extended(
              heroTag: 'add-session',
              onPressed: () =>
                  showFormSheet(context, SessionFormSheet(initialDay: _day)),
              icon: const Icon(Icons.add_rounded),
              label: Text(s.addSession),
            ),
      body: semester == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(Space.s16),
                child: EmptyHint(s.noSemesterYet, icon: Icons.info_outline),
              ),
            )
          : Column(
              children: [
                _DayChips(
                  selected: _day,
                  today: today,
                  order: order,
                  week: MonthGrid.weekOf(_now, firstDay),
                  busyDays: {for (final x in sessions) x.session.dayOfWeek},
                  onSelect: _selectDay,
                ),
                Expanded(
                  child: PageView(
                    controller: _pages,
                    onPageChanged: (i) {
                      if (!_animating) setState(() => _day = _order[i]);
                    },
                    children: [
                      for (final day in order)
                        _DayView(
                          sessions: [
                            for (final x in sessions)
                              if (x.session.dayOfWeek == day) x,
                          ],
                          clashes: clashes,
                          now: day == today ? _now : null,
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _DayChips extends StatelessWidget {
  const _DayChips({
    required this.selected,
    required this.today,
    required this.order,
    required this.week,
    required this.busyDays,
    required this.onSelect,
  });
  final int selected;
  final int today;

  /// Day numbers in display order, and this week's dates in the same order.
  final List<int> order;
  final List<DateTime> week;
  final Set<int> busyDays;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final fa = S.of(context).isFa;
    final scheme = Theme.of(context).colorScheme;
    final dateLabel = MonthGrid.of(week.first, jalali: fa).dayLabel;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, Space.s8, 12, Space.s4),
      child: Row(
        children: [
          for (final (i, day) in order.indexed)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: _DayChip(
                  name: Dates.weekdayShort(day, fa),
                  date: dateLabel(week[i]),
                  selected: day == selected,
                  isToday: day == today,
                  hasClasses: busyDays.contains(day),
                  onTap: () => onSelect(day),
                  scheme: scheme,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.name,
    required this.date,
    required this.selected,
    required this.isToday,
    required this.hasClasses,
    required this.onTap,
    required this.scheme,
  });
  final String name;
  final String date;
  final bool selected;
  final bool isToday;
  final bool hasClasses;
  final VoidCallback onTap;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final fg = selected
        ? scheme.onPrimary
        : isToday
        ? scheme.primary
        : scheme.onSurface;
    return Material(
      color: selected ? scheme.primary : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        side: BorderSide(
          color: selected
              ? scheme.primary
              : isToday
              ? scheme.primary.withValues(alpha: 0.5)
              : scheme.outlineVariant,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.md),
        onTap: onTap,
        child: SizedBox(
          height: 64,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                child: Text(
                  name,
                  style: TextStyle(
                    fontSize: 11,
                    color: selected
                        ? scheme.onPrimary.withValues(alpha: 0.85)
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                date,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
              const SizedBox(height: 3),
              // Dot = this day has classes.
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: !hasClasses
                      ? Colors.transparent
                      : selected
                      ? scheme.onPrimary
                      : scheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One day's sessions. When [now] is set (today), a red line marks the
/// current time between sessions.
class _DayView extends StatelessWidget {
  const _DayView({
    required this.sessions,
    required this.clashes,
    required this.now,
  });
  final List<SessionWithCourse> sessions;
  final Set<int> clashes;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    if (sessions.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(Space.s16),
        children: [
          EmptyHint(s.noSessionsOnDay, icon: Icons.event_available_outlined),
        ],
      );
    }

    final nowMinutes = now == null ? null : now!.hour * 60 + now!.minute;
    // The line goes before the first session that hasn't started yet
    // (or after the last one, if the day's classes are over).
    int? lineIndex;
    if (nowMinutes != null) {
      final next = sessions.indexWhere(
        (x) => toMinutes(x.session.startTime) > nowMinutes,
      );
      lineIndex = next == -1 ? sessions.length : next;
    }

    final children = <Widget>[];
    for (var i = 0; i <= sessions.length; i++) {
      if (i == lineIndex) children.add(_NowLine(now: now!));
      if (i == sessions.length) break;
      final x = sessions[i];
      children.add(
        _SessionCard(
          item: x,
          clash: clashes.contains(x.session.id),
          ongoing: nowMinutes != null && isOngoing(x.session.slot, nowMinutes),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(Space.s16, Space.s12, Space.s16, 96),
      itemCount: children.length,
      separatorBuilder: (_, _) => const SizedBox(height: Space.s12),
      itemBuilder: (_, i) => children[i],
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.item,
    required this.clash,
    required this.ongoing,
  });
  final SessionWithCourse item;
  final bool clash;
  final bool ongoing;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final fa = s.isFa;
    final scheme = Theme.of(context).colorScheme;
    final colors = context.appColors;
    final session = item.session;
    final course = item.course;
    final accent = colorFromHex(course.colorHex);

    return Container(
      decoration: ongoing
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(Radii.lg),
              border: Border.all(color: accent, width: 2),
            )
          : null,
      child: AccentCard(
        accent: accent,
        onTap: () => showFormSheet(
          context,
          SessionFormSheet(initial: session, initialDay: session.dayOfWeek),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: Space.s4),
                  Text(
                    [
                      for (final p in [session.classroom, course.instructor])
                        if (p.isNotEmpty) p,
                    ].join(' • '),
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  if (ongoing || clash) ...[
                    const SizedBox(height: Space.s8),
                    Wrap(
                      spacing: Space.s4,
                      children: [
                        if (ongoing)
                          _Badge(
                            s.ongoing,
                            fg: colors.completedFg,
                            bg: colors.completedBg,
                          ),
                        if (clash)
                          _Badge(
                            s.clash,
                            fg: colors.overdueFg,
                            bg: colors.overdueBg,
                            icon: Icons.warning_amber_rounded,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: Space.s12),
            Text(
              Dates.digits('${session.startTime} - ${session.endTime}', fa),
              textDirection: TextDirection.ltr,
              style: TextStyle(color: accent, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, {required this.fg, required this.bg, this.icon});
  final String text;
  final Color fg;
  final Color bg;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 2),
          ],
          Text(
            text,
            style: TextStyle(
              color: fg,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _NowLine extends StatelessWidget {
  const _NowLine({required this.now});
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final red = Theme.of(context).colorScheme.error;
    return Row(
      children: [
        Text(
          s.nowLine(Dates.time(now, s.isFa)),
          style: TextStyle(
            color: red,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: Space.s8),
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: red, shape: BoxShape.circle),
        ),
        Expanded(child: Container(height: 2, color: red)),
      ],
    );
  }
}
