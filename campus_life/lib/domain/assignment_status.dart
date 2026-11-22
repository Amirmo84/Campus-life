/// Runtime-derived status for an assignment (DATABASE_SCHEMA.md §2.4 and
/// Product Overview §9.1). Never stored in the database.
enum AssignmentStatus { notStarted, inProgress, extended, overdue, completed }

AssignmentStatus computeAssignmentStatus({
  required bool isCompleted,
  required DateTime originalDeadline,
  DateTime? extendedDeadline,
  required int checklistDone,
  required DateTime now,
}) {
  // A completed item is never considered overdue, regardless of dates.
  if (isCompleted) return AssignmentStatus.completed;

  final effective = extendedDeadline ?? originalDeadline;
  if (now.isAfter(effective)) return AssignmentStatus.overdue;
  if (extendedDeadline != null) return AssignmentStatus.extended;
  if (checklistDone > 0) return AssignmentStatus.inProgress;
  return AssignmentStatus.notStarted;
}

/// The deadline that actually applies (extended one wins when present).
DateTime effectiveDeadline(DateTime original, DateTime? extended) =>
    extended ?? original;
