import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/database.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final activeSemesterProvider = StreamProvider<Semester?>(
  (ref) => ref.watch(databaseProvider).watchActiveSemester(),
);

/// Helper: re-run a semester-scoped query whenever the active semester changes.
Stream<List<T>> _forActiveSemester<T>(
  Ref ref,
  Stream<List<T>> Function(AppDatabase db, int semesterId) query,
) {
  final semester = ref.watch(activeSemesterProvider).value;
  if (semester == null) return Stream.value(const []);
  return query(ref.watch(databaseProvider), semester.id);
}

final coursesProvider = StreamProvider<List<Course>>(
  (ref) => _forActiveSemester(ref, (db, id) => db.watchCourses(id)),
);

final sessionsProvider = StreamProvider<List<SessionWithCourse>>(
  (ref) => _forActiveSemester(ref, (db, id) => db.watchSessions(id)),
);

final assignmentsProvider = StreamProvider<List<AssignmentView>>(
  (ref) =>
      _forActiveSemester(ref, (db, id) => db.watchAssignments(semesterId: id)),
);

final examsProvider = StreamProvider<List<ExamWithCourse>>(
  (ref) => _forActiveSemester(ref, (db, id) => db.watchExams(semesterId: id)),
);

final phasesProvider = StreamProvider<List<PhaseWithCourse>>(
  (ref) => _forActiveSemester(ref, (db, id) => db.watchSemesterPhases(id)),
);

final eventsProvider = StreamProvider<List<Event>>(
  (ref) => ref.watch(databaseProvider).watchEvents(),
);

// ───────────────────────── Settings ─────────────────────────
// TODO: persist these (shared_preferences) — currently reset on restart.

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.system;
  void set(ThemeMode mode) => state = mode;
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class LocaleNotifier extends Notifier<Locale> {
  @override
  Locale build() => const Locale('fa');
  void set(Locale locale) => state = locale;
}

final localeProvider = NotifierProvider<LocaleNotifier, Locale>(
  LocaleNotifier.new,
);

// ───────────────────────── Per-course (Course Details) ─────────────────────────

final courseProvider = StreamProvider.family<Course?, int>(
  (ref, courseId) => ref.watch(databaseProvider).watchCourse(courseId),
);

final courseAssignmentsProvider =
    StreamProvider.family<List<AssignmentView>, int>(
      (ref, courseId) =>
          ref.watch(databaseProvider).watchAssignments(courseId: courseId),
    );

final checklistProvider = StreamProvider.family<List<ChecklistItem>, int>(
  (ref, assignmentId) =>
      ref.watch(databaseProvider).watchChecklist(assignmentId),
);

final courseProjectsProvider = StreamProvider.family<List<ProjectView>, int>(
  (ref, courseId) => ref.watch(databaseProvider).watchProjects(courseId),
);

final courseExamsProvider = StreamProvider.family<List<ExamWithCourse>, int>(
  (ref, courseId) => ref.watch(databaseProvider).watchExams(courseId: courseId),
);
