import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../domain/assignment_status.dart';
import 'tables.dart';

export 'tables.dart';

part 'database.g.dart';

/// A timetable session together with its course.
/// Keys used in the `app_settings` table.
abstract final class SettingKeys {
  static const themeMode = 'theme_mode'; // light | dark | system
  static const locale = 'locale'; // fa | en
  static const weekStart = 'week_start'; // sat | sun | mon
  static const name = 'profile.name';
  static const studentNumber = 'profile.student_number';
  static const major = 'profile.major';
  static const faculty = 'profile.faculty';
  static const photo = 'profile.photo'; // base64 JPEG
}

class DataStats {
  const DataStats({
    required this.bytes,
    required this.semesters,
    required this.courses,
    required this.assignments,
    required this.exams,
    required this.projects,
    required this.events,
  });
  final int bytes;
  final int semesters, courses, assignments, exams, projects, events;
}

typedef SessionWithCourse = ({TimetableSession session, Course course});

/// Converts a session into the shape used by the pure timetable rules.
extension SessionSlot on TimetableSession {
  ({int id, int day, String start, String end}) get slot =>
      (id: id, day: dayOfWeek, start: startTime, end: endTime);
}

/// An assignment with its course and checklist progress.
class AssignmentView {
  AssignmentView({
    required this.assignment,
    required this.course,
    required this.checklistTotal,
    required this.checklistDone,
  });
  final Assignment assignment;
  final Course course;
  final int checklistTotal;
  final int checklistDone;

  DateTime get deadline => effectiveDeadline(
    assignment.originalDeadline,
    assignment.extendedDeadline,
  );

  AssignmentStatus statusAt(DateTime now) => computeAssignmentStatus(
    isCompleted: assignment.isCompleted,
    originalDeadline: assignment.originalDeadline,
    extendedDeadline: assignment.extendedDeadline,
    checklistDone: checklistDone,
    now: now,
  );
}

typedef ExamWithCourse = ({Exam exam, Course course});

typedef ProjectWithCourse = ({Project project, Course course});

typedef PhaseWithCourse = ({
  ProjectPhase phase,
  Project project,
  Course course,
});

class PhaseView {
  PhaseView({required this.phase, required this.tasks});
  final ProjectPhase phase;
  final List<ProjectTask> tasks;
  int get tasksDone => tasks.where((t) => t.isCompleted).length;
}

class ProjectView {
  ProjectView({required this.project, required this.phases});
  final Project project;
  final List<PhaseView> phases;
  int get phasesDone => phases.where((p) => p.phase.isCompleted).length;

  /// First unfinished phase — the one the student is currently working on.
  PhaseView? get currentPhase {
    for (final p in phases) {
      if (!p.phase.isCompleted) return p;
    }
    return null;
  }
}

@DriftDatabase(
  tables: [
    Semesters,
    Courses,
    TimetableSessions,
    Assignments,
    ChecklistItems,
    Projects,
    ProjectPhases,
    ProjectTasks,
    Exams,
    Events,
    AppSettings,
    NotificationLog,
    DeadlineExtensions,
    EventPosters,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'campuslife'));

  @override
  /// v1: the 10 tables of DATABASE_SCHEMA.md.
  /// v2: + app_settings (preferences and student profile).
  /// v3: + notification_log (scheduled and recent notifications).
  /// v4: + deadline_extensions (extension history); exams.title and
  ///     exams.description; project_phases.description.
  /// v5: + event_posters; events.description.
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) await m.createTable(appSettings);
      if (from < 3) await m.createTable(notificationLog);
      if (from < 4) {
        await m.addColumn(exams, exams.title);
        await m.addColumn(exams, exams.description);
        await m.addColumn(projectPhases, projectPhases.description);
        await m.createTable(deadlineExtensions);
        // Until v4 only the latest extension was kept: record it as the
        // first history entry (from the original deadline).
        await customStatement(
          'INSERT INTO deadline_extensions '
          '(assignment_id, previous_deadline, new_deadline, reason, created_at) '
          'SELECT id, original_deadline, extended_deadline, extension_reason, '
          'created_at FROM assignments WHERE extended_deadline IS NOT NULL',
        );
      }
      if (from < 5) {
        await m.addColumn(events, events.description);
        await m.createTable(eventPosters);
      }
    },
    beforeOpen: (details) async {
      // Required for ON DELETE CASCADE to work in SQLite.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  // ───────────────────────── Settings & profile ─────────────────────────

  Future<Map<String, String>> getAllSettings() async => {
    for (final row in await select(appSettings).get()) row.key: row.value,
  };

  Stream<Map<String, String>> watchAllSettings() =>
      select(appSettings)
          .watch()
          .map((rows) => {for (final row in rows) row.key: row.value});

  /// Saves a setting; `null` removes it.
  Future<void> setSetting(String key, String? value) => value == null
      ? (delete(appSettings)..where((s) => s.key.equals(key))).go()
      : into(appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: value),
        );

  Future<void> setSettings(Map<String, String?> values) =>
      transaction(() async {
        for (final e in values.entries) {
          await setSetting(e.key, e.value);
        }
      });

  // ───────────────────────── Storage stats ─────────────────────────

  /// Database size and how much is stored, for Data management (SCR_09).
  Stream<DataStats> watchDataStats() =>
      customSelect(
        'SELECT '
        '(SELECT COUNT(*) FROM semesters) AS semesters, '
        '(SELECT COUNT(*) FROM courses) AS courses, '
        '(SELECT COUNT(*) FROM assignments) AS assignments, '
        '(SELECT COUNT(*) FROM exams) AS exams, '
        '(SELECT COUNT(*) FROM projects) AS projects, '
        '(SELECT COUNT(*) FROM events) AS events',
        readsFrom: {semesters, courses, assignments, exams, projects, events},
      ).watchSingle().asyncMap((row) async {
        final pages = await customSelect('PRAGMA page_count').getSingle();
        final pageSize = await customSelect('PRAGMA page_size').getSingle();
        return DataStats(
          bytes:
              (pages.data.values.first as int) *
              (pageSize.data.values.first as int),
          semesters: row.read<int>('semesters'),
          courses: row.read<int>('courses'),
          assignments: row.read<int>('assignments'),
          exams: row.read<int>('exams'),
          projects: row.read<int>('projects'),
          events: row.read<int>('events'),
        );
      });

  // ───────────────────────── Notification log ─────────────────────────

  /// Replaces every future entry with [upcoming] (the new reminder plan).
  /// Past entries — already delivered — are kept as history, except those
  /// older than [keepHistory].
  Future<void> replaceUpcomingNotifications(
    List<NotificationLogCompanion> upcoming, {
    required DateTime now,
    Duration keepHistory = const Duration(days: 30),
  }) => transaction(() async {
    final nowMs = now.millisecondsSinceEpoch;
    final oldestMs = now.subtract(keepHistory).millisecondsSinceEpoch;
    await (delete(notificationLog)..where(
          (n) =>
              n.fireAt.isBiggerThanValue(nowMs) |
              n.fireAt.isSmallerThanValue(oldestMs),
        ))
        .go();
    await batch((b) => b.insertAll(notificationLog, upcoming));
  });

  /// Records a notification shown right away (test, backup result…).
  Future<int> logNotification(NotificationLogCompanion entry) =>
      into(notificationLog).insert(entry);

  /// Every logged notification, newest first.
  Stream<List<LoggedNotification>> watchNotificationLog() => (select(
    notificationLog,
  )..orderBy([(n) => OrderingTerm.desc(n.fireAt)])).watch();

  // ───────────────────────── Semesters ─────────────────────────

  /// The single non-archived semester, or null before onboarding.
  Stream<Semester?> watchActiveSemester() =>
      (select(semesters)
            ..where((s) => s.isArchived.equals(false))
            ..orderBy([(s) => OrderingTerm.desc(s.id)])
            ..limit(1))
          .watchSingleOrNull();

  Stream<List<Semester>> watchArchivedSemesters() =>
      (select(semesters)
            ..where((s) => s.isArchived.equals(true))
            ..orderBy([(s) => OrderingTerm.desc(s.startDate)]))
          .watch();

  /// Archives the current semester (if any) and starts a fresh, empty one.
  /// Unfinished work stays in the archived semester (Product Overview §8).
  Future<int> startNewSemester({
    required String title,
    required DateTime start,
    required DateTime end,
  }) => transaction(() async {
    await (update(semesters)..where((s) => s.isArchived.equals(false))).write(
      const SemestersCompanion(isArchived: Value(true)),
    );
    return into(semesters).insert(
      SemestersCompanion.insert(
        title: title,
        startDate: start,
        endDate: end,
        createdAt: DateTime.now(),
      ),
    );
  });

  /// Archives a semester. A [gpa] is saved only when given, so archiving
  /// never erases one that was entered earlier.
  Future<void> archiveSemester(int id, {double? gpa}) =>
      (update(semesters)..where((s) => s.id.equals(id))).write(
        SemestersCompanion(
          isArchived: const Value(true),
          gpa: gpa == null ? const Value.absent() : Value(gpa),
        ),
      );

  Future<void> updateSemester(Semester semester) =>
      update(semesters).replace(semester);

  /// Deletes a semester and — through ON DELETE CASCADE — all its courses,
  /// sessions, assignments, projects and exams.
  Future<void> deleteSemester(int id) =>
      (delete(semesters)..where((s) => s.id.equals(id))).go();

  /// Number of courses per semester id.
  Stream<Map<int, int>> watchCourseCounts() {
    final count = courses.id.count();
    final q = selectOnly(courses)
      ..addColumns([courses.semesterId, count])
      ..groupBy([courses.semesterId]);
    return q.watch().map(
      (rows) => {
        for (final r in rows) r.read(courses.semesterId)!: r.read(count) ?? 0,
      },
    );
  }

  // ───────────────────────── Courses ─────────────────────────

  Stream<List<Course>> watchCourses(int semesterId) =>
      (select(courses)
            ..where((c) => c.semesterId.equals(semesterId))
            ..orderBy([(c) => OrderingTerm.asc(c.title)]))
          .watch();

  Stream<Course?> watchCourse(int id) =>
      (select(courses)..where((c) => c.id.equals(id))).watchSingleOrNull();

  Future<int> addCourse(CoursesCompanion entry) async {
    final id = await into(courses).insert(entry);
    await _recalcCredits(entry.semesterId.value);
    return id;
  }

  Future<void> deleteCourse(Course course) async {
    await (delete(courses)..where((c) => c.id.equals(course.id))).go();
    await _recalcCredits(course.semesterId);
  }

  Future<void> _recalcCredits(int semesterId) async {
    final sum = courses.credits.sum();
    final total =
        await (selectOnly(courses)
              ..addColumns([sum])
              ..where(courses.semesterId.equals(semesterId)))
            .map((r) => r.read(sum) ?? 0)
            .getSingle();
    await (update(semesters)..where((s) => s.id.equals(semesterId))).write(
      SemestersCompanion(totalCredits: Value(total)),
    );
  }

  Future<void> updateCourse(Course course) async {
    await update(courses).replace(course);
    await _recalcCredits(course.semesterId);
  }

  /// WHERE clause for queries joined with `courses`: filter by semester and/or
  /// course (no filter = everything).
  Expression<bool> _scope(
    int? semesterId,
    int? courseId,
    GeneratedColumn<int> courseIdColumn,
  ) {
    Expression<bool> where = const Constant(true);
    if (semesterId != null) {
      where = where & courses.semesterId.equals(semesterId);
    }
    if (courseId != null) {
      where = where & courseIdColumn.equals(courseId);
    }
    return where;
  }

  // ───────────────────────── Timetable ─────────────────────────

  Stream<List<SessionWithCourse>> watchSessions(int semesterId) {
    final q =
        select(timetableSessions).join([
            innerJoin(
              courses,
              courses.id.equalsExp(timetableSessions.courseId),
            ),
          ])
          ..where(courses.semesterId.equals(semesterId))
          ..orderBy([
            OrderingTerm.asc(timetableSessions.dayOfWeek),
            OrderingTerm.asc(timetableSessions.startTime),
          ]);
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          (
            session: r.readTable(timetableSessions),
            course: r.readTable(courses),
          ),
      ],
    );
  }

  Future<int> addSession(TimetableSessionsCompanion entry) =>
      into(timetableSessions).insert(entry);

  /// The same class on several days (e.g. Saturday and Monday, 8–10):
  /// one session per day, all or none.
  Future<void> addSessions(Iterable<TimetableSessionsCompanion> entries) =>
      transaction(() async {
        for (final e in entries) {
          await into(timetableSessions).insert(e);
        }
      });

  Future<void> updateSession(TimetableSession session) =>
      update(timetableSessions).replace(session);

  Future<void> deleteSession(int id) =>
      (delete(timetableSessions)..where((t) => t.id.equals(id))).go();

  // ───────────────────────── Assignments ─────────────────────────

  /// Assignments of a semester and/or a single course, with checklist
  /// progress, ordered by effective deadline.
  Stream<List<AssignmentView>> watchAssignments({
    int? semesterId,
    int? courseId,
  }) {
    final total = checklistItems.id.count();
    final done = checklistItems.id.count(
      filter: checklistItems.isDone.equals(true),
    );
    final q =
        select(assignments).join([
            innerJoin(courses, courses.id.equalsExp(assignments.courseId)),
            leftOuterJoin(
              checklistItems,
              checklistItems.assignmentId.equalsExp(assignments.id),
            ),
          ])
          ..addColumns([total, done])
          ..where(_scope(semesterId, courseId, assignments.courseId))
          ..groupBy([assignments.id]);
    return q.watch().map((rows) {
      final list = [
        for (final r in rows)
          AssignmentView(
            assignment: r.readTable(assignments),
            course: r.readTable(courses),
            checklistTotal: r.read(total) ?? 0,
            checklistDone: r.read(done) ?? 0,
          ),
      ]..sort((a, b) => a.deadline.compareTo(b.deadline));
      return list;
    });
  }

  Stream<List<ChecklistItem>> watchChecklist(int assignmentId) =>
      (select(checklistItems)
            ..where((c) => c.assignmentId.equals(assignmentId))
            ..orderBy([(c) => OrderingTerm.asc(c.sortOrder)]))
          .watch();

  Future<int> addAssignment(
    AssignmentsCompanion entry, {
    List<String> checklist = const [],
  }) => transaction(() async {
    final id = await into(assignments).insert(entry);
    for (var i = 0; i < checklist.length; i++) {
      await into(checklistItems).insert(
        ChecklistItemsCompanion.insert(
          assignmentId: id,
          title: checklist[i],
          sortOrder: Value(i),
        ),
      );
    }
    return id;
  });

  Future<void> setChecklistDone(int itemId, bool done) =>
      (update(checklistItems)..where((c) => c.id.equals(itemId))).write(
        ChecklistItemsCompanion(isDone: Value(done)),
      );

  Future<void> setAssignmentCompleted(int id, bool completed) =>
      (update(assignments)..where((a) => a.id.equals(id))).write(
        AssignmentsCompanion(isCompleted: Value(completed)),
      );

  /// Keeps `original_deadline` untouched and records the extension separately
  /// (Product Overview §9.2).
  /// Extends an assignment: the original deadline stays, the new one and
  /// its reason become current, and the change is added to the history.
  Future<void> extendDeadline(
    int id,
    DateTime newDeadline,
    String? reason, {
    DateTime? now,
  }) => transaction(() async {
    final a = await (select(
      assignments,
    )..where((a) => a.id.equals(id))).getSingle();
    await into(deadlineExtensions).insert(
      DeadlineExtensionsCompanion.insert(
        assignmentId: id,
        previousDeadline: a.extendedDeadline ?? a.originalDeadline,
        newDeadline: newDeadline,
        reason: Value(reason),
        createdAt: now ?? DateTime.now(),
      ),
    );
    await (update(assignments)..where((a) => a.id.equals(id))).write(
      AssignmentsCompanion(
        extendedDeadline: Value(newDeadline),
        extensionReason: Value(reason),
      ),
    );
  });

  /// An assignment's extensions, oldest first.
  Stream<List<DeadlineExtension>> watchExtensions(int assignmentId) =>
      (select(deadlineExtensions)
            ..where((e) => e.assignmentId.equals(assignmentId))
            ..orderBy([
              (e) => OrderingTerm.asc(e.createdAt),
              (e) => OrderingTerm.asc(e.id),
            ]))
          .watch();

  Future<void> updateAssignment(
    int id, {
    required String title,
    String? description,
    required DateTime originalDeadline,
  }) => (update(assignments)..where((a) => a.id.equals(id))).write(
    AssignmentsCompanion(
      title: Value(title),
      description: Value(description),
      originalDeadline: Value(originalDeadline),
    ),
  );

  /// Appends a checklist item at the end of the assignment's list.
  Future<int> addChecklistItem(int assignmentId, String title) async {
    final maxOrder = checklistItems.sortOrder.max();
    final current =
        await (selectOnly(checklistItems)
              ..addColumns([maxOrder])
              ..where(checklistItems.assignmentId.equals(assignmentId)))
            .map((r) => r.read(maxOrder))
            .getSingle();
    return into(checklistItems).insert(
      ChecklistItemsCompanion.insert(
        assignmentId: assignmentId,
        title: title,
        sortOrder: Value((current ?? -1) + 1),
      ),
    );
  }

  Future<void> deleteChecklistItem(int id) =>
      (delete(checklistItems)..where((c) => c.id.equals(id))).go();

  Future<void> deleteAssignment(int id) =>
      (delete(assignments)..where((a) => a.id.equals(id))).go();

  // ───────────────────────── Exams ─────────────────────────

  Stream<List<ExamWithCourse>> watchExams({int? semesterId, int? courseId}) {
    final q =
        select(exams)
            .join([innerJoin(courses, courses.id.equalsExp(exams.courseId))])
          ..where(_scope(semesterId, courseId, exams.courseId))
          ..orderBy([OrderingTerm.asc(exams.examDate)]);
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          (exam: r.readTable(exams), course: r.readTable(courses)),
      ],
    );
  }

  Future<int> addExam(ExamsCompanion entry) => into(exams).insert(entry);

  Future<void> setExamPrep(int id, int percent) =>
      (update(exams)..where((e) => e.id.equals(id))).write(
        ExamsCompanion(prepPercent: Value(percent.clamp(0, 100))),
      );

  Future<void> updateExam(Exam exam) => update(exams).replace(exam);

  Future<void> deleteExam(int id) =>
      (delete(exams)..where((e) => e.id.equals(id))).go();

  // ───────────────────────── Projects ─────────────────────────

  /// Projects of a course with their phases (by phase number) and tasks,
  /// loaded in one joined query and grouped in Dart.
  Stream<List<ProjectView>> watchProjects(int courseId) {
    final q =
        select(projects).join([
            leftOuterJoin(
              projectPhases,
              projectPhases.projectId.equalsExp(projects.id),
            ),
            leftOuterJoin(
              projectTasks,
              projectTasks.phaseId.equalsExp(projectPhases.id),
            ),
          ])
          ..where(projects.courseId.equals(courseId))
          ..orderBy([
            OrderingTerm.asc(projects.createdAt),
            OrderingTerm.asc(projectPhases.phaseNumber),
            OrderingTerm.asc(projectTasks.id),
          ]);
    return q.watch().map((rows) {
      final byProject = <int, ProjectView>{};
      final byPhase = <int, PhaseView>{};
      for (final r in rows) {
        final project = r.readTable(projects);
        final view = byProject.putIfAbsent(
          project.id,
          () => ProjectView(project: project, phases: []),
        );
        final phase = r.readTableOrNull(projectPhases);
        if (phase == null) continue;
        final phaseView = byPhase.putIfAbsent(phase.id, () {
          final pv = PhaseView(phase: phase, tasks: []);
          view.phases.add(pv);
          return pv;
        });
        final task = r.readTableOrNull(projectTasks);
        if (task != null) phaseView.tasks.add(task);
      }
      return byProject.values.toList();
    });
  }

  Future<int> addProject({
    required int courseId,
    required String title,
    String? description,
  }) => into(projects).insert(
    ProjectsCompanion.insert(
      courseId: courseId,
      title: title,
      description: Value(description),
      createdAt: DateTime.now(),
    ),
  );

  Future<void> updateProject(
    int id, {
    required String title,
    String? description,
  }) => (update(projects)..where((p) => p.id.equals(id))).write(
    ProjectsCompanion(title: Value(title), description: Value(description)),
  );

  Future<void> deleteProject(int id) =>
      (delete(projects)..where((p) => p.id.equals(id))).go();

  /// Adds a phase numbered after the project's current last phase.
  Future<int> addPhase({
    required int projectId,
    required String title,
    required DateTime deadline,
    String? description,
  }) async {
    final maxNumber = projectPhases.phaseNumber.max();
    final current =
        await (selectOnly(projectPhases)
              ..addColumns([maxNumber])
              ..where(projectPhases.projectId.equals(projectId)))
            .map((r) => r.read(maxNumber))
            .getSingle();
    return into(projectPhases).insert(
      ProjectPhasesCompanion.insert(
        projectId: projectId,
        phaseNumber: (current ?? 0) + 1,
        title: title,
        deadline: deadline,
        description: Value(description),
      ),
    );
  }

  Future<void> updatePhase(
    int id, {
    required String title,
    required DateTime deadline,
    String? description,
  }) => (update(projectPhases)..where((p) => p.id.equals(id))).write(
    ProjectPhasesCompanion(
      title: Value(title),
      deadline: Value(deadline),
      description: Value(description),
    ),
  );

  Future<void> setPhaseCompleted(int id, bool done) =>
      (update(projectPhases)..where((p) => p.id.equals(id))).write(
        ProjectPhasesCompanion(isCompleted: Value(done)),
      );

  Future<void> deletePhase(int id) =>
      (delete(projectPhases)..where((p) => p.id.equals(id))).go();

  Future<int> addTask(int phaseId, String title) =>
      into(projectTasks)
          .insert(ProjectTasksCompanion.insert(phaseId: phaseId, title: title));

  Future<void> setTaskCompleted(int id, bool done) =>
      (update(projectTasks)..where((t) => t.id.equals(id))).write(
        ProjectTasksCompanion(isCompleted: Value(done)),
      );

  Future<void> deleteTask(int id) =>
      (delete(projectTasks)..where((t) => t.id.equals(id))).go();

  /// Every project of a semester with its course (used by search).
  Stream<List<ProjectWithCourse>> watchSemesterProjects(int semesterId) {
    final q = select(projects).join([
      innerJoin(courses, courses.id.equalsExp(projects.courseId)),
    ])..where(courses.semesterId.equals(semesterId));
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          (project: r.readTable(projects), course: r.readTable(courses)),
      ],
    );
  }

  /// Every project phase of a semester, with its project and course
  /// (used by the calendar).
  Stream<List<PhaseWithCourse>> watchSemesterPhases(int semesterId) {
    final q =
        select(projectPhases).join([
            innerJoin(projects, projects.id.equalsExp(projectPhases.projectId)),
            innerJoin(courses, courses.id.equalsExp(projects.courseId)),
          ])
          ..where(courses.semesterId.equals(semesterId))
          ..orderBy([OrderingTerm.asc(projectPhases.deadline)]);
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          (
            phase: r.readTable(projectPhases),
            project: r.readTable(projects),
            course: r.readTable(courses),
          ),
      ],
    );
  }

  // ───────────────────────── Events ─────────────────────────

  Stream<List<Event>> watchEvents() =>
      (select(events)..orderBy([(e) => OrderingTerm.asc(e.eventDate)])).watch();

  Future<int> addEvent(EventsCompanion entry) => into(events).insert(entry);

  Future<void> updateEvent(Event event) => update(events).replace(event);

  Future<void> deleteEvent(int id) =>
      (delete(events)..where((e) => e.id.equals(id))).go();

  /// The event's poster, or null.
  Stream<Uint8List?> watchPoster(int eventId) =>
      (select(eventPosters)..where((p) => p.eventId.equals(eventId)))
          .watchSingleOrNull()
          .map((p) => p?.image);

  /// Sets ([image]) or removes (null) the event's poster.
  Future<void> setPoster(int eventId, Uint8List? image) => image == null
      ? (delete(eventPosters)..where((p) => p.eventId.equals(eventId))).go()
      : into(eventPosters).insertOnConflictUpdate(
          EventPostersCompanion.insert(eventId: Value(eventId), image: image),
        );
}
