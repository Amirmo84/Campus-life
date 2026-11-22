import 'package:campus_life/data/database.dart';
import 'package:campus_life/domain/assignment_status.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<int> seedCourse(int semesterId, {int credits = 3}) => db.addCourse(
    CoursesCompanion.insert(
      semesterId: semesterId,
      title: 'Data Structures',
      code: 'CE204',
      instructor: 'Dr. M',
      credits: Value(credits),
      colorHex: '#2563EB',
      createdAt: DateTime(2026, 9, 1),
    ),
  );

  test('startNewSemester archives the previous active semester', () async {
    final first = await db.startNewSemester(
      title: 'Fall',
      start: DateTime(2026, 9, 1),
      end: DateTime(2027, 1, 1),
    );
    final second = await db.startNewSemester(
      title: 'Spring',
      start: DateTime(2027, 2, 1),
      end: DateTime(2027, 6, 1),
    );

    final active = await db.watchActiveSemester().first;
    expect(active!.id, second);
    final archived = await db.watchArchivedSemesters().first;
    expect(archived.map((s) => s.id), [first]);
  });

  test('credits are totalled on the semester', () async {
    final sem = await db.startNewSemester(
      title: 'Fall',
      start: DateTime(2026, 9, 1),
      end: DateTime(2027, 1, 1),
    );
    await seedCourse(sem, credits: 3);
    await seedCourse(sem, credits: 2);
    expect((await db.watchActiveSemester().first)!.totalCredits, 5);
  });

  test('assignment view aggregates checklist progress and status', () async {
    final sem = await db.startNewSemester(
      title: 'Fall',
      start: DateTime(2026, 9, 1),
      end: DateTime(2027, 1, 1),
    );
    final course = await seedCourse(sem);
    final id = await db.addAssignment(
      AssignmentsCompanion.insert(
        courseId: course,
        title: 'HW3: AVL',
        originalDeadline: DateTime(2026, 11, 13, 23, 59),
        createdAt: DateTime(2026, 11, 1),
      ),
      checklist: ['Q1', 'Q2', 'Q3'],
    );
    final items = await db.watchChecklist(id).first;
    await db.setChecklistDone(items[0].id, true);
    await db.setChecklistDone(items[1].id, true);

    var view = (await db.watchAssignments(semesterId: sem).first).single;
    expect(view.checklistTotal, 3);
    expect(view.checklistDone, 2);
    expect(view.statusAt(DateTime(2026, 11, 10)), AssignmentStatus.inProgress);

    // Extension keeps the original deadline.
    await db.extendDeadline(id, DateTime(2026, 11, 16, 23, 59), 'Agreed');
    view = (await db.watchAssignments(semesterId: sem).first).single;
    expect(view.assignment.originalDeadline, DateTime(2026, 11, 13, 23, 59));
    expect(view.deadline, DateTime(2026, 11, 16, 23, 59));
    expect(view.statusAt(DateTime(2026, 11, 14)), AssignmentStatus.extended);
  });

  test('deleting a course cascades to its assignments and checklist', () async {
    final sem = await db.startNewSemester(
      title: 'Fall',
      start: DateTime(2026, 9, 1),
      end: DateTime(2027, 1, 1),
    );
    final courseId = await seedCourse(sem);
    await db.addAssignment(
      AssignmentsCompanion.insert(
        courseId: courseId,
        title: 'HW1',
        originalDeadline: DateTime(2026, 11, 13),
        createdAt: DateTime(2026, 11, 1),
      ),
      checklist: ['Q1'],
    );
    final course = (await db.watchCourses(sem).first).single;
    await db.deleteCourse(course);

    expect(await db.select(db.assignments).get(), isEmpty);
    expect(await db.select(db.checklistItems).get(), isEmpty);
    expect((await db.watchActiveSemester().first)!.totalCredits, 0);
  });

  test('projects group phases (numbered) and tasks', () async {
    final sem = await db.startNewSemester(
      title: 'Fall',
      start: DateTime(2026, 9, 1),
      end: DateTime(2027, 1, 1),
    );
    final course = await seedCourse(sem);
    final p = await db.addProject(courseId: course, title: 'Compiler');
    final ph1 = await db.addPhase(
      projectId: p,
      title: 'Lexer',
      deadline: DateTime(2026, 11, 1),
    );
    final ph2 = await db.addPhase(
      projectId: p,
      title: 'Parser',
      deadline: DateTime(2026, 12, 1),
    );
    await db.addTask(ph1, 'Tokens');
    await db.addTask(ph1, 'Tests');
    await db.setPhaseCompleted(ph1, true);
    await db.addProject(courseId: course, title: 'Empty project');

    final list = await db.watchProjects(course).first;
    expect(list.map((v) => v.project.title), ['Compiler', 'Empty project']);
    final compiler = list.first;
    expect(compiler.phases.map((p) => p.phase.phaseNumber), [1, 2]);
    expect(compiler.phases.first.tasks.map((t) => t.title), [
      'Tokens',
      'Tests',
    ]);
    expect(compiler.phasesDone, 1);
    expect(compiler.currentPhase!.phase.id, ph2);
    expect(list.last.phases, isEmpty);

    // Deleting a phase cascades to its tasks.
    await db.deletePhase(ph1);
    expect(await db.select(db.projectTasks).get(), isEmpty);
  });

  test('checklist items append in order and queries scope by course', () async {
    final sem = await db.startNewSemester(
      title: 'Fall',
      start: DateTime(2026, 9, 1),
      end: DateTime(2027, 1, 1),
    );
    final c1 = await seedCourse(sem);
    final c2 = await seedCourse(sem);
    final a = await db.addAssignment(
      AssignmentsCompanion.insert(
        courseId: c1,
        title: 'HW1',
        originalDeadline: DateTime(2026, 11, 13),
        createdAt: DateTime(2026, 11, 1),
      ),
      checklist: ['Q1'],
    );
    await db.addChecklistItem(a, 'Q2');
    await db.addAssignment(
      AssignmentsCompanion.insert(
        courseId: c2,
        title: 'Other course',
        originalDeadline: DateTime(2026, 11, 13),
        createdAt: DateTime(2026, 11, 1),
      ),
    );

    expect((await db.watchChecklist(a).first).map((i) => i.title), [
      'Q1',
      'Q2',
    ]);
    expect(
      (await db.watchAssignments(courseId: c1).first).single.assignment.id,
      a,
    );
    expect(await db.watchAssignments(semesterId: sem).first, hasLength(2));
  });
}
