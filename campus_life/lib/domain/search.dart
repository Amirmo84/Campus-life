/// Global search over the current semester and events (design SCR_10).
/// Pure — no Flutter, no database access.
library;

import '../core/l10n/strings.dart';
import '../core/utils/dates.dart';
import '../core/utils/numbers.dart';
import '../data/database.dart';
import 'reminders.dart' show CourseTab, ReminderTarget;

enum SearchKind { course, assignment, project, exam, classSession, event }

class SearchResult {
  const SearchResult({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.target,
    required this.rank,
  });

  final SearchKind kind;
  final String title;
  final String subtitle;

  /// Where tapping the result goes (a course tab or an event).
  final ReminderTarget target;

  /// Lower is better: 0 title starts with the query, 1 title contains it,
  /// 2 only another field matches.
  final int rank;
}

class SearchSource {
  const SearchSource({
    this.courses = const [],
    this.sessions = const [],
    this.assignments = const [],
    this.projects = const [],
    this.phases = const [],
    this.exams = const [],
    this.events = const [],
  });

  final List<Course> courses;
  final List<SessionWithCourse> sessions;
  final List<AssignmentView> assignments;
  final List<ProjectWithCourse> projects;
  final List<PhaseWithCourse> phases;
  final List<ExamWithCourse> exams;
  final List<Event> events;
}

/// Makes Persian text comparable regardless of how it was typed:
/// Arabic ي/ك → Persian ی/ک, half-spaces (ZWNJ) and diacritics removed,
/// Persian/Arabic digits → ASCII, lower case, spaces collapsed.
String normalizeForSearch(String text) {
  var t = normalizeDigits(text).toLowerCase();
  t = t
      .replaceAll('ي', 'ی')
      .replaceAll('ى', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll('ة', 'ه')
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      // Half-space: "داده‌ها", "داده ها" and "دادهها" all match each other.
      .replaceAll('‌', '')
      .replaceAll(RegExp('[ً-ْٰ]'), ''); // harakat
  return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Results for [query] (all words must match, in any order), best first.
List<SearchResult> search(String query, SearchSource src, S s) {
  final words = normalizeForSearch(query)
      .split(' ')
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return const [];

  // Spaces are ignored when matching, so "داده ها" also finds "داده‌ها".
  String squash(String t) => normalizeForSearch(t).replaceAll(' ', '');
  final squashed = [for (final w in words) w.replaceAll(' ', '')];
  final out = <SearchResult>[];

  void consider({
    required SearchKind kind,
    required String title,
    required List<String?> otherFields,
    required String subtitle,
    required ReminderTarget target,
  }) {
    final t = squash(title);
    final all = [t, for (final f in otherFields) squash(f ?? '')].join('|');
    if (!squashed.every(all.contains)) return;
    final rank = t.startsWith(squashed.first)
        ? 0
        : squashed.every(t.contains)
        ? 1
        : 2;
    out.add(
      SearchResult(
        kind: kind,
        title: title,
        subtitle: subtitle,
        target: target,
        rank: rank,
      ),
    );
  }

  final fa = s.isFa;
  for (final c in src.courses) {
    consider(
      kind: SearchKind.course,
      title: c.title,
      otherFields: [c.code, c.instructor, c.defaultRoom],
      subtitle: [
        for (final p in [c.code, c.instructor])
          if (p.isNotEmpty) p,
      ].join(' • '),
      target: ReminderTarget.course(c.id, CourseTab.overview),
    );
  }
  for (final a in src.assignments) {
    consider(
      kind: SearchKind.assignment,
      title: a.assignment.title,
      otherFields: [a.assignment.description, a.course.title],
      subtitle: '${a.course.title} • ${Dates.dayMonth(a.deadline, fa)}',
      target: ReminderTarget.course(a.course.id, CourseTab.assignments),
    );
  }
  for (final p in src.projects) {
    consider(
      kind: SearchKind.project,
      title: p.project.title,
      otherFields: [p.project.description, p.course.title],
      subtitle: p.course.title,
      target: ReminderTarget.course(p.course.id, CourseTab.projects),
    );
  }
  for (final x in src.phases) {
    consider(
      kind: SearchKind.project,
      title: '${s.phaseN(x.phase.phaseNumber)}: ${x.phase.title}',
      otherFields: [x.project.title, x.course.title, x.phase.description],
      subtitle: '${x.project.title} • ${Dates.dayMonth(x.phase.deadline, fa)}',
      target: ReminderTarget.course(x.course.id, CourseTab.projects),
    );
  }
  for (final x in src.exams) {
    consider(
      kind: SearchKind.exam,
      title: '${s.examLabel(x.exam.examType, x.exam.title)} ${x.course.title}',
      otherFields: [x.exam.topics, x.exam.classroom, x.exam.description],
      subtitle: [
        Dates.dayMonth(x.exam.examDate, fa),
        if (x.exam.classroom.isNotEmpty) x.exam.classroom,
      ].join(' • '),
      target: ReminderTarget.course(x.course.id, CourseTab.exams),
    );
  }
  for (final x in src.sessions) {
    consider(
      kind: SearchKind.classSession,
      title: x.course.title,
      otherFields: [x.session.classroom, x.course.instructor],
      subtitle: [
        Dates.weekdayName(x.session.dayOfWeek, fa),
        x.session.startTime,
        if (x.session.classroom.isNotEmpty) x.session.classroom,
      ].join(' • '),
      target: ReminderTarget.course(x.course.id, CourseTab.overview),
    );
  }
  for (final e in src.events) {
    consider(
      kind: SearchKind.event,
      title: e.title,
      otherFields: [
        e.location,
        e.organizer,
        e.description,
        s.eventCategory(e.category),
      ],
      subtitle: '${Dates.dayMonthTime(e.eventDate, fa)} • ${e.location}',
      target: ReminderTarget.event(e.id),
    );
  }

  // Best rank first; within a rank, keep a stable order by kind.
  out.sort((a, b) {
    final r = a.rank.compareTo(b.rank);
    return r != 0 ? r : a.kind.index.compareTo(b.kind.index);
  });
  return out;
}
