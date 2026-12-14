/// Builds the calendar agenda: everything that happens on a given day
/// (classes, assignment deadlines, project phases, exams, events), as one
/// time-ordered list. Pure — no Flutter, no database access.
library;

import '../core/utils/dates.dart';
import '../data/database.dart';
import 'assignment_status.dart';

enum AgendaKind { classSession, assignment, phase, exam, event }

class AgendaItem {
  const AgendaItem({
    required this.kind,
    required this.time,
    required this.title,
    this.subtitle,
    this.course,
    this.refId,
    this.done = false,
    this.status,
  });

  final AgendaKind kind;
  final DateTime time;
  final String title;
  final String? subtitle;

  /// The related course (null for events).
  final Course? course;

  /// ID of the underlying row (session, assignment, phase, exam or event).
  final int? refId;
  final bool done;

  /// Only for assignments.
  final AssignmentStatus? status;
}

/// Raw data the agenda is built from.
class AgendaSource {
  const AgendaSource({
    this.semester,
    this.sessions = const [],
    this.assignments = const [],
    this.phases = const [],
    this.exams = const [],
    this.events = const [],
  });

  final Semester? semester;
  final List<SessionWithCourse> sessions;
  final List<AssignmentView> assignments;
  final List<PhaseWithCourse> phases;
  final List<ExamWithCourse> exams;
  final List<Event> events;
}

/// Which kinds and which course to show. `courseId == null` = all courses.
/// Events have no course, so a course filter hides them.
class AgendaFilter {
  const AgendaFilter({
    this.kinds = const {...AgendaKind.values},
    this.courseId,
  });
  final Set<AgendaKind> kinds;
  final int? courseId;

  bool allows(AgendaKind kind, Course? course) =>
      kinds.contains(kind) && (courseId == null || course?.id == courseId);

  AgendaFilter copyWith({Set<AgendaKind>? kinds, int? Function()? courseId}) =>
      AgendaFilter(
        kinds: kinds ?? this.kinds,
        courseId: courseId == null ? this.courseId : courseId(),
      );
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Whether weekly classes run on [day]: inside the semester's date range.
bool _inSemester(Semester? semester, DateTime day) =>
    semester != null &&
    !day.isBefore(dateOnly(semester.startDate)) &&
    !day.isAfter(dateOnly(semester.endDate));

/// Everything on [day], filtered and sorted by time.
List<AgendaItem> agendaForDay(
  DateTime day,
  AgendaSource src, {
  AgendaFilter filter = const AgendaFilter(),
  DateTime? now,
}) {
  final d = dateOnly(day);
  final items = <AgendaItem>[];
  void add(AgendaItem item) {
    if (filter.allows(item.kind, item.course)) items.add(item);
  }

  // Weekly classes repeat on their weekday within the semester.
  if (_inSemester(src.semester, d)) {
    final weekday = Dates.persianWeekday(d);
    for (final x in src.sessions) {
      if (x.session.dayOfWeek != weekday) continue;
      final p = x.session.startTime.split(':');
      add(
        AgendaItem(
          kind: AgendaKind.classSession,
          time: DateTime(
            d.year,
            d.month,
            d.day,
            int.parse(p[0]),
            int.parse(p[1]),
          ),
          title: x.course.title,
          subtitle: [
            '${x.session.startTime}–${x.session.endTime}',
            if (x.session.classroom.isNotEmpty) x.session.classroom,
          ].join(' • '),
          course: x.course,
          refId: x.session.id,
        ),
      );
    }
  }

  for (final a in src.assignments) {
    if (!sameDay(a.deadline, d)) continue;
    add(
      AgendaItem(
        kind: AgendaKind.assignment,
        time: a.deadline,
        title: a.assignment.title,
        subtitle: a.course.title,
        course: a.course,
        refId: a.assignment.id,
        done: a.assignment.isCompleted,
        status: a.statusAt(now ?? DateTime.now()),
      ),
    );
  }

  for (final x in src.phases) {
    if (!sameDay(x.phase.deadline, d)) continue;
    add(
      AgendaItem(
        kind: AgendaKind.phase,
        time: x.phase.deadline,
        title: '${x.project.title}: ${x.phase.title}',
        subtitle: x.course.title,
        course: x.course,
        refId: x.phase.id,
        done: x.phase.isCompleted,
      ),
    );
  }

  for (final x in src.exams) {
    if (!sameDay(x.exam.examDate, d)) continue;
    add(
      AgendaItem(
        kind: AgendaKind.exam,
        time: x.exam.examDate,
        title: x.course.title,
        subtitle: switch ([
          ?x.exam.title,
          if (x.exam.classroom.isNotEmpty) x.exam.classroom,
        ].join(' • ')) {
          '' => null, // no empty line in the day list
          final text => text,
        },
        course: x.course,
        refId: x.exam.id,
      ),
    );
  }

  for (final e in src.events) {
    if (!sameDay(e.eventDate, d)) continue;
    add(
      AgendaItem(
        kind: AgendaKind.event,
        time: e.eventDate,
        title: e.title,
        subtitle: e.location,
        refId: e.id,
      ),
    );
  }

  items.sort((a, b) => a.time.compareTo(b.time));
  return items;
}

/// Kinds that have something on each day in [days] — for the dots under
/// calendar cells. Weekly classes are left out (they would mark nearly every
/// day and hide the important dots).
Map<DateTime, Set<AgendaKind>> markersFor(
  Iterable<DateTime> days,
  AgendaSource src, {
  AgendaFilter filter = const AgendaFilter(),
}) {
  final wanted = {for (final d in days) dateOnly(d)};
  final out = <DateTime, Set<AgendaKind>>{};
  void mark(DateTime when, AgendaKind kind, Course? course) {
    final d = dateOnly(when);
    if (wanted.contains(d) && filter.allows(kind, course)) {
      (out[d] ??= {}).add(kind);
    }
  }

  for (final a in src.assignments) {
    mark(a.deadline, AgendaKind.assignment, a.course);
  }
  for (final x in src.phases) {
    mark(x.phase.deadline, AgendaKind.phase, x.course);
  }
  for (final x in src.exams) {
    mark(x.exam.examDate, AgendaKind.exam, x.course);
  }
  for (final e in src.events) {
    mark(e.eventDate, AgendaKind.event, null);
  }
  return out;
}
