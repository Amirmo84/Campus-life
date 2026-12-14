/// Decides which reminder notifications should exist right now.
///
/// The app never edits reminders one by one: whenever data or settings
/// change, it recomputes the whole plan with [planReminders] and replaces the
/// scheduled notifications. That covers the spec's rules for free (Product
/// Overview §6): a changed deadline gets a new time, a completed or deleted
/// item simply drops out of the plan.
///
/// Pure — no Flutter, no plugin, no database access.
library;

import '../core/l10n/strings.dart';
import '../core/utils/dates.dart';
import 'agenda.dart';

enum ReminderKind { assignment, phase, exam, event, classSession, system }

/// Where tapping the notification should take the user.
/// Encoded in the notification payload as `course:<id>:<tab>` or
/// `event:<id>`.
class ReminderTarget {
  const ReminderTarget.course(this.id, this.tab) : isEvent = false;
  const ReminderTarget.event(this.id) : isEvent = true, tab = 0;

  final int id;
  final int tab;
  final bool isEvent;

  String encode() => isEvent ? 'event:$id' : 'course:$id:$tab';

  static ReminderTarget? decode(String? payload) {
    final parts = payload?.split(':') ?? const [];
    if (parts.length == 2 && parts[0] == 'event') {
      final id = int.tryParse(parts[1]);
      return id == null ? null : ReminderTarget.event(id);
    }
    if (parts.length == 3 && parts[0] == 'course') {
      final id = int.tryParse(parts[1]);
      final tab = int.tryParse(parts[2]);
      return id == null || tab == null ? null : ReminderTarget.course(id, tab);
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is ReminderTarget &&
      other.id == id &&
      other.tab == tab &&
      other.isEvent == isEvent;

  @override
  int get hashCode => Object.hash(id, tab, isEvent);
}

/// Course Details tab indices (kept in sync with CourseDetailsScreen).
abstract final class CourseTab {
  static const overview = 0, assignments = 1, projects = 2, exams = 3;
}

class PlannedReminder {
  const PlannedReminder({
    required this.id,
    required this.kind,
    required this.fireAt,
    required this.subjectAt,
    required this.title,
    required this.body,
    this.target,
  });

  /// Notification id: stable for the same item and slot, so plans can be
  /// compared and tests can rely on it.
  final int id;
  final ReminderKind kind;

  /// When the notification is shown.
  final DateTime fireAt;

  /// When the thing itself happens (deadline, exam, class, event).
  final DateTime subjectAt;
  final String title;
  final String body;
  final ReminderTarget? target;
}

class ReminderSettings {
  const ReminderSettings({
    this.enabled = true,
    this.assignments = true,
    this.phases = true,
    this.exams = true,
    this.events = true,
    this.classes = false,
    this.leadMinutes = 1440,
  });

  final bool enabled;
  final bool assignments;
  final bool phases;
  final bool exams;
  final bool events;

  /// Off by default: a reminder before every class would be daily noise.
  final bool classes;

  /// The "default reminder time" for deadlines (assignments, phases).
  final int leadMinutes;

  static const leadOptions = [60, 180, 1440, 2880];

  static const _keys = (
    enabled: 'notif.enabled',
    assignments: 'notif.assignments',
    phases: 'notif.phases',
    exams: 'notif.exams',
    events: 'notif.events',
    classes: 'notif.classes',
    lead: 'notif.lead_minutes',
  );

  factory ReminderSettings.fromSettings(Map<String, String> s) {
    bool flag(String key, bool fallback) =>
        s[key] == null ? fallback : s[key] == 'true';
    const d = ReminderSettings();
    return ReminderSettings(
      enabled: flag(_keys.enabled, d.enabled),
      assignments: flag(_keys.assignments, d.assignments),
      phases: flag(_keys.phases, d.phases),
      exams: flag(_keys.exams, d.exams),
      events: flag(_keys.events, d.events),
      classes: flag(_keys.classes, d.classes),
      leadMinutes: int.tryParse(s[_keys.lead] ?? '') ?? d.leadMinutes,
    );
  }

  Map<String, String> toSettings() => {
    _keys.enabled: '$enabled',
    _keys.assignments: '$assignments',
    _keys.phases: '$phases',
    _keys.exams: '$exams',
    _keys.events: '$events',
    _keys.classes: '$classes',
    _keys.lead: '$leadMinutes',
  };

  ReminderSettings copyWith({
    bool? enabled,
    bool? assignments,
    bool? phases,
    bool? exams,
    bool? events,
    bool? classes,
    int? leadMinutes,
  }) => ReminderSettings(
    enabled: enabled ?? this.enabled,
    assignments: assignments ?? this.assignments,
    phases: phases ?? this.phases,
    exams: exams ?? this.exams,
    events: events ?? this.events,
    classes: classes ?? this.classes,
    leadMinutes: leadMinutes ?? this.leadMinutes,
  );
}

/// How far ahead to schedule, and the most notifications to keep pending
/// (iOS only keeps 64; Samsung caps alarms per app).
const reminderHorizon = Duration(days: 14);
const maxPendingReminders = 50;

/// "today at 23:59" / "tomorrow at 23:59" / "25 Aban 23:59", relative to [from].
String whenPhrase(S s, DateTime when, DateTime from) {
  final days = Dates.daysUntil(when, from);
  final time = Dates.time(when, s.isFa);
  return switch (days) {
    0 => '${s.todayAt} $time',
    1 => '${s.tomorrowAt} $time',
    _ => Dates.dayMonthTime(when, s.isFa),
  };
}

/// Every reminder that should be scheduled, soonest first, within
/// [reminderHorizon] and capped at [maxPendingReminders].
List<PlannedReminder> planReminders(
  AgendaSource src,
  ReminderSettings settings,
  DateTime now,
  S s,
) {
  if (!settings.enabled) return const [];
  final until = now.add(reminderHorizon);
  final out = <PlannedReminder>[];

  void add({
    required ReminderKind kind,
    required int id,
    required DateTime fireAt,
    required DateTime subjectAt,
    required String title,
    required String body,
    ReminderTarget? target,
  }) {
    if (!fireAt.isAfter(now) || fireAt.isAfter(until)) return;
    out.add(
      PlannedReminder(
        id: id,
        kind: kind,
        fireAt: fireAt,
        subjectAt: subjectAt,
        title: title,
        body: body,
        target: target,
      ),
    );
  }

  // Assignments: at the default lead time, and 1 hour before.
  if (settings.assignments) {
    for (final a in src.assignments) {
      if (a.assignment.isCompleted) continue;
      final due = a.deadline; // extended deadline wins
      final leads = {settings.leadMinutes, 60};
      var slot = 0;
      for (final lead in leads) {
        final fireAt = due.subtract(Duration(minutes: lead));
        add(
          kind: ReminderKind.assignment,
          id: _id(ReminderKind.assignment, a.assignment.id, slot++),
          fireAt: fireAt,
          subjectAt: due,
          title: s.reminderDue(whenPhrase(s, due, fireAt)),
          body: '${a.assignment.title} • ${a.course.title}',
          target: ReminderTarget.course(a.course.id, CourseTab.assignments),
        );
      }
    }
  }

  // Project phases: at the default lead time.
  if (settings.phases) {
    for (final x in src.phases) {
      if (x.phase.isCompleted) continue;
      final due = x.phase.deadline;
      final fireAt = due.subtract(Duration(minutes: settings.leadMinutes));
      add(
        kind: ReminderKind.phase,
        id: _id(ReminderKind.phase, x.phase.id, 0),
        fireAt: fireAt,
        subjectAt: due,
        title: s.reminderPhaseDue(whenPhrase(s, due, fireAt)),
        body: '${x.project.title}: ${x.phase.title} • ${x.course.title}',
        target: ReminderTarget.course(x.course.id, CourseTab.projects),
      );
    }
  }

  // Exams: 3 days and 1 day before, and 08:00 that morning (if the exam is
  // later than that).
  if (settings.exams) {
    for (final x in src.exams) {
      final at = x.exam.examDate;
      final morning = DateTime(at.year, at.month, at.day, 8);
      final fires = [
        at.subtract(const Duration(days: 3)),
        at.subtract(const Duration(days: 1)),
        if (morning.isBefore(at)) morning,
      ];
      for (var i = 0; i < fires.length; i++) {
        add(
          kind: ReminderKind.exam,
          id: _id(ReminderKind.exam, x.exam.id, i),
          fireAt: fires[i],
          subjectAt: at,
          title: s.reminderExam(s.examLabel(x.exam.examType, x.exam.title)),
          body: [
            x.course.title,
            if (x.exam.classroom.isNotEmpty) x.exam.classroom,
            whenPhrase(s, at, fires[i]),
          ].join(' • '),
          target: ReminderTarget.course(x.course.id, CourseTab.exams),
        );
      }
    }
  }

  // Events with their reminder switch on: 1 hour before.
  if (settings.events) {
    for (final e in src.events) {
      if (!e.hasReminder) continue;
      final fireAt = e.eventDate.subtract(const Duration(hours: 1));
      add(
        kind: ReminderKind.event,
        id: _id(ReminderKind.event, e.id, 0),
        fireAt: fireAt,
        subjectAt: e.eventDate,
        title: e.title,
        body:
            '${s.reminderEventStarts(whenPhrase(s, e.eventDate, fireAt))} • '
            '${e.location}',
        target: ReminderTarget.event(e.id),
      );
    }
  }

  // Classes: 15 minutes before each occurrence within the horizon (only
  // inside the semester's dates, like the calendar).
  if (settings.classes && src.semester != null) {
    for (var d = 0; d <= reminderHorizon.inDays; d++) {
      final day = DateTime(now.year, now.month, now.day + d);
      for (final item in agendaForDay(
        day,
        AgendaSource(semester: src.semester, sessions: src.sessions),
      )) {
        final x = src.sessions.firstWhere((s) => s.session.id == item.refId);
        add(
          kind: ReminderKind.classSession,
          id: _id(ReminderKind.classSession, x.session.id, d),
          fireAt: item.time.subtract(const Duration(minutes: 15)),
          subjectAt: item.time,
          title: s.reminderClass,
          body: [
            x.course.title,
            if (x.session.classroom.isNotEmpty) x.session.classroom,
          ].join(' • '),
          target: ReminderTarget.course(x.course.id, CourseTab.overview),
        );
      }
    }
  }

  out.sort((a, b) => a.fireAt.compareTo(b.fireAt));
  return out.length > maxPendingReminders
      ? out.sublist(0, maxPendingReminders)
      : out;
}

/// Stable notification id: kind (1–6) × 10,000,000 + row id × 100 + slot.
/// Fits comfortably in Android's 32-bit notification ids.
int _id(ReminderKind kind, int rowId, int slot) =>
    (kind.index + 1) * 10000000 + rowId * 100 + slot;
