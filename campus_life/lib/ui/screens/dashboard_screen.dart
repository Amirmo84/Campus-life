import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/dates.dart';
import '../../data/database.dart';
import '../../domain/assignment_status.dart';
import '../../providers.dart';
import '../shell.dart';
import '../widgets/apple.dart';
import '../widgets/common.dart';
import 'course_details/course_details_screen.dart';
import 'notifications/notifications_screen.dart';
import 'quick_add.dart';
import 'search/search_screen.dart';
import 'semesters/semester_form_sheet.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key, required this.onOpenTab});
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final semesterAsync = ref.watch(activeSemesterProvider);
    final semester = semesterAsync.value;
    // For quick add's course step (watched so it's loaded when tapped).
    final courses = ref.watch(coursesProvider).value ?? const <Course>[];
    final firstName = ref.watch(profileProvider).value?.firstName;

    if (semester == null) {
      return Scaffold(
        body: SafeArea(
          child: semesterAsync.isLoading
              ? const Center(child: CupertinoActivityIndicator())
              : semesterAsync.hasError
              ? Center(child: Text('${semesterAsync.error}'))
              : const _WelcomeEmptyState(),
        ),
      );
    }
    return LargeTitlePage(
      title: firstName == null ? s.hello : s.helloName(firstName),
      actions: [
        CircleGlyphButton(
          tooltip: s.searchTitle,
          icon: CupertinoIcons.search,
          onPressed: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const SearchScreen())),
        ),
        const _NotificationsBell(),
      ],
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'quick-add',
        onPressed: () =>
            showQuickAdd(context, semester: semester, courses: courses),
        icon: const Icon(CupertinoIcons.add),
        label: Text(s.quickAdd),
      ),
      slivers: [_DashboardBody(semester: semester, onOpenTab: onOpenTab)],
    );
  }
}

class _WelcomeEmptyState extends StatelessWidget {
  const _WelcomeEmptyState();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Space.s32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/logo.png', width: 120, height: 120),
            const SizedBox(height: Space.s24),
            Text(
              s.welcomeTitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: Space.s12),
            Text(
              s.welcomeBody,
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: Space.s32),
            FilledButton.icon(
              onPressed: () => showSemesterSheet(context),
              icon: const Icon(CupertinoIcons.add),
              label: Text(s.createSemester),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardBody extends ConsumerWidget {
  const _DashboardBody({required this.semester, required this.onOpenTab});
  final Semester semester;
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final fa = s.isFa;
    final theme = Theme.of(context);
    final c = context.appColors;
    final now = DateTime.now();

    final sessions = ref.watch(sessionsProvider).value ?? const [];
    final assignments = ref.watch(assignmentsProvider).value ?? const [];
    final exams = ref.watch(examsProvider).value ?? const [];

    final today = Dates.persianWeekday(now);
    final todaySessions = sessions
        .where((x) => x.session.dayOfWeek == today)
        .toList();
    final active = assignments.where((a) => !a.assignment.isCompleted).toList();
    final upcomingExams = exams
        .where((e) => !e.exam.examDate.isBefore(now))
        .take(3)
        .toList();

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(
        Space.s16,
        0,
        Space.s16,
        bottomClearance(context),
      ),
      sliver: SliverList.list(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: Space.s4,
              bottom: Space.s16,
            ),
            child: Text(
              '${Dates.fullDate(now, fa)} • ${semester.title}',
              style: theme.textTheme.bodyMedium?.copyWith(color: c.label2),
            ),
          ),
          Row(
            children: [
              _StatTile(
                icon: CupertinoIcons.chart_bar_alt_fill,
                color: const Color(0xFF5856D6),
                label: s.gpa,
                value: semester.gpa == null
                    ? '—'
                    : Dates.digits(semester.gpa!.toStringAsFixed(2), fa),
              ),
              const SizedBox(width: 10),
              _StatTile(
                icon: CupertinoIcons.square_stack_3d_up_fill,
                color: theme.colorScheme.primary,
                label: s.currentCredits,
                value: Dates.digits(s.credits(semester.totalCredits), fa),
              ),
              const SizedBox(width: 10),
              _StatTile(
                icon: CupertinoIcons.checkmark_seal_fill,
                color: const Color(0xFFFF9500),
                label: s.activeAssignments,
                value: Dates.digits(s.tasks(active.length), fa),
              ),
            ],
          ),

          // Today's classes
          SectionHeader(
            s.todayClasses,
            action: s.seeAll,
            onAction: () => onOpenTab(Tabs.timetable),
          ),
          if (todaySessions.isEmpty)
            EmptyHint(s.noClassesToday, icon: CupertinoIcons.sun_max)
          else
            for (final x in todaySessions)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.s8),
                child: AccentCard(
                  accent: colorFromHex(x.course.colorHex),
                  onTap: () => CourseDetailsScreen.open(context, x.course.id),
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Dates.digits(x.session.startTime, fa),
                            style: theme.textTheme.titleSmall,
                          ),
                          Text(
                            Dates.digits(x.session.endTime, fa),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(width: Space.s16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              x.course.title,
                              style: theme.textTheme.titleMedium,
                            ),
                            Text(
                              [
                                for (final p in [
                                  x.session.classroom,
                                  x.course.instructor,
                                ])
                                  if (p.isNotEmpty) p,
                              ].join(' • '),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

          // Deadlines
          SectionHeader(
            s.deadlines,
            action: s.seeAll,
            onAction: () => onOpenTab(Tabs.courses),
          ),
          if (active.isEmpty)
            EmptyHint(s.noDeadlines, icon: CupertinoIcons.checkmark_circle)
          else
            for (final a in active.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: Space.s8),
                child: _AssignmentTile(view: a, now: now),
              ),

          // Exams
          SectionHeader(s.upcomingExams),
          if (upcomingExams.isEmpty)
            EmptyHint(s.noExams, icon: CupertinoIcons.book)
          else
            for (final e in upcomingExams)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.s8),
                child: AccentCard(
                  accent: colorFromHex(e.course.colorHex),
                  onTap: () => CourseDetailsScreen.open(
                    context,
                    e.course.id,
                    tab: CourseDetailsScreen.examsTab,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${s.examLabel(e.exam.examType, e.exam.title)} ${e.course.title}',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              [
                                Dates.dayMonth(e.exam.examDate, fa),
                                if (e.exam.classroom.isNotEmpty)
                                  e.exam.classroom,
                              ].join(' • '),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: Space.s12),
                      _Countdown(
                        days: Dates.daysUntil(e.exam.examDate, now),
                        color: colorFromHex(e.course.colorHex),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

/// Days to go, large, in the course's tint.
class _Countdown extends StatelessWidget {
  const _Countdown({required this.days, required this.color});
  final int days;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 56),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: ShapeDecoration(
        color: color.withValues(alpha: 0.12),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(Radii.md),
        ),
      ),
      child: days <= 0
          ? Text(
              s.daysLeft(days),
              style: text.titleSmall?.copyWith(color: color),
            )
          : Column(
              children: [
                Text(
                  Dates.digits(days, s.isFa),
                  style: text.headlineSmall?.copyWith(
                    color: color,
                    height: 1.1,
                  ),
                ),
                Text(
                  s.daysUnit(days),
                  style: text.labelSmall?.copyWith(color: color),
                ),
              ],
            ),
    );
  }
}

/// A small summary card: tinted glyph, the figure, its label.
class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.appColors;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
        decoration: ShapeDecoration(
          color: c.cell,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(Radii.lg),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: Space.s12),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                value,
                maxLines: 1,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(color: c.label2),
            ),
          ],
        ),
      ),
    );
  }
}

class _AssignmentTile extends StatelessWidget {
  const _AssignmentTile({required this.view, required this.now});
  final AssignmentView view;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final fa = s.isFa;
    final status = view.statusAt(now);
    final a = view.assignment;
    final dateLabel = status == AssignmentStatus.extended
        ? '${s.status(status)}: ${Dates.dayMonth(a.extendedDeadline!, fa)}'
        : Dates.dayMonth(view.deadline, fa);
    return AccentCard(
      accent: colorFromHex(view.course.colorHex),
      onTap: () => CourseDetailsScreen.open(
        context,
        view.course.id,
        tab: CourseDetailsScreen.assignmentsTab,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  a.title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: Space.s8),
              StatusChip(status),
            ],
          ),
          const SizedBox(height: Space.s4),
          Text(
            [
              view.course.title,
              dateLabel,
              if (view.checklistTotal > 0)
                Dates.digits(
                  s.progress(view.checklistDone, view.checklistTotal),
                  fa,
                ),
            ].join(' • '),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Bell that opens Reminders & notifications; the badge counts reminders
/// due in the next 24 hours.
class _NotificationsBell extends ConsumerWidget {
  const _NotificationsBell();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final now = DateTime.now();
    final soon = now.add(const Duration(hours: 24));
    final enabled = ref.watch(reminderSettingsProvider).enabled;
    final count = !enabled
        ? 0
        : (ref.watch(notificationLogProvider).value ?? const [])
              .where((n) => n.fireAt.isAfter(now) && n.fireAt.isBefore(soon))
              .length;
    return CircleGlyphButton(
      tooltip: s.notificationsTitle,
      icon: CupertinoIcons.bell,
      onPressed: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const NotificationsScreen())),
      badge: (glyph) => Badge(
        isLabelVisible: count > 0,
        offset: const Offset(10, -10),
        label: Text(Dates.digits(count, s.isFa)),
        child: glyph,
      ),
    );
  }
}
