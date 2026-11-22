import 'package:campus_life/core/utils/dates.dart';
import 'package:campus_life/domain/assignment_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final deadline = DateTime(2026, 11, 13, 23, 59);
  final before = DateTime(2026, 11, 10);
  final after = DateTime(2026, 11, 14);

  AssignmentStatus status({
    bool done = false,
    DateTime? extended,
    int checked = 0,
    required DateTime now,
  }) => computeAssignmentStatus(
    isCompleted: done,
    originalDeadline: deadline,
    extendedDeadline: extended,
    checklistDone: checked,
    now: now,
  );

  group('computeAssignmentStatus', () {
    test('not started when nothing checked and before deadline', () {
      expect(status(now: before), AssignmentStatus.notStarted);
    });

    test('in progress when some checklist items are done', () {
      expect(status(now: before, checked: 2), AssignmentStatus.inProgress);
    });

    test('overdue after deadline when not completed', () {
      expect(status(now: after, checked: 2), AssignmentStatus.overdue);
    });

    test('completed is never overdue, even past the deadline', () {
      expect(status(now: after, done: true), AssignmentStatus.completed);
    });

    test('extended while before the extended deadline', () {
      expect(
        status(now: after, extended: DateTime(2026, 11, 16)),
        AssignmentStatus.extended,
      );
    });

    test('extended wins over in-progress', () {
      expect(
        status(now: before, checked: 1, extended: DateTime(2026, 11, 16)),
        AssignmentStatus.extended,
      );
    });

    test('overdue once the extended deadline has also passed', () {
      expect(
        status(now: DateTime(2026, 11, 17), extended: DateTime(2026, 11, 16)),
        AssignmentStatus.overdue,
      );
    });
  });

  group('Dates', () {
    test('persianWeekday maps Saturday=1 … Friday=7', () {
      expect(Dates.persianWeekday(DateTime(2026, 11, 14)), 1); // Saturday
      expect(Dates.persianWeekday(DateTime(2026, 11, 16)), 3); // Monday
      expect(Dates.persianWeekday(DateTime(2026, 11, 20)), 7); // Friday
    });

    test('Persian digits', () {
      expect(Dates.digits('18.45', true), '۱۸.۴۵');
      expect(Dates.digits('18.45', false), '18.45');
    });

    test('Jalali formatting: 10 Nov 2026 is 19 Aban 1405', () {
      expect(Dates.dayMonth(DateTime(2026, 11, 10), true), '۱۹ آبان');
    });
  });
}
