import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/dates.dart';
import '../../data/database.dart';
import '../../domain/assignment_status.dart';
import '../../providers.dart';
import '../shell.dart';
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
    final semesterAsync = ref.watch(activeSemesterProvider);
    final semester = semesterAsync.value;
    // For quick add's course step (watched so it's loaded when tapped).
    final courses = ref.watch(coursesProvider).value ?? const <Course>[];
    return Scaffold(
      floatingActionButton: semester == null
          ? null
          : FloatingActionButton.extended(
              heroTag: 'quick-add',
              onPressed: () =>
                  showQuickAdd(context, semester: semester, courses: courses),
              icon: const Icon(Icons.add_rounded),
              label: Text(S.of(context).quickAdd),
            ),
      body: SafeArea(
        child: semesterAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('$e')),
          data: (semester) => semester == null
              ? const _WelcomeEmptyState()
              : _DashboardBody(semester: semester, onOpenTab: onOpenTab),
        ),
      ),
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
              icon: const Icon(Icons.add_rounded),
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
    final now = DateTime.now();

    final sessions = ref.watch(sessionsProvider).value ?? const [];
    final assignments = ref.watch(assignmentsProvider).value ?? const [];
    final exams = ref.watch(examsProvider).value ?? const [];
    final firstName = ref.watch(profileProvider).value?.firstName;

    final today = Dates.persianWeekday(now);
    final todaySessions = sessions
        .where((x) => x.session.dayOfWeek == today)
        .toList();
    final active = assignments.where((a) => !a.assignment.isCompleted).toList();
    final upcomingExams = exams
        .where((e) => !e.exam.examDate.isBefore(now))
        .take(3)
        .toList();

    return ListView(
      // Bottom room so the quick-add button never covers the last card.
      padding: const EdgeInsets.fromLTRB(Space.s16, Space.s16, Space.s16, 96),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                firstName == null ? s.hello : s.helloName(firstName),
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: s.searchTitle,
              icon: const Icon(Icons.search_rounded),
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const SearchScreen())),
            ),
            const _NotificationsBell(),
          ],
        ),
        const SizedBox(height: Space.s4),
        Text(
          '${Dates.fullDate(now, fa)} • ${semester.title}',
          style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: Space.s20),
        Row(
          children: [
            _StatTile(
              label: s.gpa,
              value: semester.gpa == null
                  ? '—'
                  : Dates.digits(semester.gpa!.toStringAsFixed(2), fa),
            ),
            const SizedBox(width: Space.s8),
            _StatTile(
              label: s.currentCredits,
              value: Dates.digits(s.credits(semester.totalCredits), fa),
            ),
            const SizedBox(width: Space.s8),
            _StatTile(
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
          EmptyHint(s.noClassesToday, icon: Icons.event_available_outlined)
        else
          for (final x in todaySessions)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s8),
              child: AccentCard(
                accent: colorFromHex(x.course.colorHex),
                onTap: () => CourseDetailsScreen.open(context, x.course.id),
                child: Row(
                  children: [
                    Text(
                      Dates.digits(x.session.startTime, fa),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: Space.s16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            x.course.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            [
                              for (final p in [
                                x.session.classroom,
                                x.course.instructor,
                              ])
                                if (p.isNotEmpty) p,
                            ].join(' • '),
                            style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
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
          EmptyHint(s.noDeadlines, icon: Icons.task_alt_rounded)
        else
          for (final a in active.take(5))
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s8),
              child: _AssignmentTile(view: a, now: now),
            ),

        // Exams
        SectionHeader(s.upcomingExams),
        if (upcomingExams.isEmpty)
          EmptyHint(s.noExams, icon: Icons.school_outlined)
        else
          for (final e in upcomingExams)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s8),
              child: AccentCard(
                accent: theme.colorScheme.tertiary,
                onTap: () => CourseDetailsScreen.open(
                  context,
                  e.course.id,
                  tab: CourseDetailsScreen.examsTab,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${s.examLabel(e.exam.examType, e.exam.title)} ${e.course.title}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: Space.s4),
                    Text(
                      [
                        Dates.dayMonth(e.exam.examDate, fa),
                        if (e.exam.classroom.isNotEmpty) e.exam.classroom,
                        Dates.digits(
                          s.daysLeft(Dates.daysUntil(e.exam.examDate, now)),
                          fa,
                        ),
                      ].join(' • '),
                      style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(Space.s12),
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(Radii.lg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 12, color: scheme.onPrimaryContainer),
            ),
            const SizedBox(height: Space.s4),
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: scheme.onPrimaryContainer,
              ),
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
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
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
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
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
    return IconButton(
      tooltip: s.notificationsTitle,
      onPressed: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const NotificationsScreen())),
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text(Dates.digits(count, s.isFa)),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}
