// ignore_for_file: recursive_getters
import 'package:drift/drift.dart';

/// Stores [DateTime] as a Unix epoch **millisecond** INTEGER, as required by
/// DATABASE_SCHEMA.md (Drift's default would be seconds).
class EpochMsConverter extends TypeConverter<DateTime, int> {
  const EpochMsConverter();
  @override
  DateTime fromSql(int fromDb) => DateTime.fromMillisecondsSinceEpoch(fromDb);
  @override
  int toSql(DateTime value) => value.millisecondsSinceEpoch;
}

const epochMs = EpochMsConverter();

// 2.1
class Semesters extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  IntColumn get startDate => integer().map(epochMs)();
  IntColumn get endDate => integer().map(epochMs)();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  RealColumn get gpa => real().nullable()();
  IntColumn get totalCredits => integer().withDefault(const Constant(0))();
  IntColumn get createdAt => integer().map(epochMs)();
}

// 2.2
class Courses extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get semesterId =>
      integer().references(Semesters, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  TextColumn get code => text()();
  TextColumn get instructor => text()();
  IntColumn get credits => integer()
      .withDefault(const Constant(3))
      .check(credits.isBetweenValues(1, 6))();
  TextColumn get colorHex => text()();
  TextColumn get defaultRoom => text().nullable()();
  IntColumn get createdAt => integer().map(epochMs)();
}

// 2.3
class TimetableSessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get courseId =>
      integer().references(Courses, #id, onDelete: KeyAction.cascade)();

  /// 1 = Saturday … 7 = Friday (Persian week).
  IntColumn get dayOfWeek => integer().check(dayOfWeek.isBetweenValues(1, 7))();
  TextColumn get startTime => text()(); // "08:00"
  TextColumn get endTime => text()(); // "10:00"
  TextColumn get classroom => text()();
  BoolColumn get repeatWeekly => boolean().withDefault(const Constant(true))();
}

// 2.4
class Assignments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get courseId =>
      integer().references(Courses, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  TextColumn get description => text().nullable()();
  IntColumn get originalDeadline => integer().map(epochMs)();
  IntColumn get extendedDeadline => integer().nullable().map(epochMs)();
  TextColumn get extensionReason => text().nullable()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer().map(epochMs)();
}

// 2.5
class ChecklistItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get assignmentId =>
      integer().references(Assignments, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  BoolColumn get isDone => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

// 2.6
class Projects extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get courseId =>
      integer().references(Courses, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  TextColumn get description => text().nullable()();
  IntColumn get createdAt => integer().map(epochMs)();
}

// 2.7
class ProjectPhases extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get projectId =>
      integer().references(Projects, #id, onDelete: KeyAction.cascade)();
  IntColumn get phaseNumber => integer()();
  TextColumn get title => text()();

  /// Schema v4 (Product Overview §3.4.2: each phase has a description).
  TextColumn get description => text().nullable()();
  IntColumn get deadline => integer().map(epochMs)();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
}

// 2.8
class ProjectTasks extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get phaseId =>
      integer().references(ProjectPhases, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
}

// 2.9
class Exams extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get courseId =>
      integer().references(Courses, #id, onDelete: KeyAction.cascade)();

  /// 'midterm' | 'final' | 'quiz'
  TextColumn get examType => text()();

  /// Schema v4 (Product Overview §3.4.3): an optional name such as
  /// "Quiz 2", and notes. Without a title the type is shown.
  TextColumn get title => text().nullable()();
  TextColumn get description => text().nullable()();
  IntColumn get examDate => integer().map(epochMs)();
  TextColumn get classroom => text()();
  TextColumn get seatNumber => text().nullable()();
  TextColumn get topics => text().nullable()();
  IntColumn get prepPercent => integer()
      .withDefault(const Constant(0))
      .check(prepPercent.isBetweenValues(0, 100))();
}

/// Every deadline extension of an assignment (schema v4, Product Overview
/// §9.2: the original deadline is kept, and the history of extensions and
/// their reasons must not be lost). `assignments.extended_deadline` and
/// `extension_reason` still hold the latest one, for quick reads.
@DataClassName('DeadlineExtension')
class DeadlineExtensions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get assignmentId =>
      integer().references(Assignments, #id, onDelete: KeyAction.cascade)();

  /// The deadline in force before this extension.
  IntColumn get previousDeadline => integer().map(epochMs)();
  IntColumn get newDeadline => integer().map(epochMs)();
  TextColumn get reason => text().nullable()();

  /// When the extension was recorded.
  IntColumn get createdAt => integer().map(epochMs)();
}

// 2.10
class Events extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();

  /// 'academic' | 'workshop' | 'seminar' | 'cultural' | 'sports' | 'personal' | 'other'
  TextColumn get category => text()();
  IntColumn get eventDate => integer().map(epochMs)();
  TextColumn get location => text()();
  BoolColumn get hasReminder => boolean().withDefault(const Constant(false))();
  TextColumn get organizer => text().nullable()();

  /// Added in schema v5 (Product Overview §3.6).
  TextColumn get description => text().nullable()();
}

/// An event's poster image (JPEG, scaled down when picked). Its own table so
/// the event list doesn't load images. Schema v5.
@DataClassName('EventPoster')
class EventPosters extends Table {
  IntColumn get eventId =>
      integer().references(Events, #id, onDelete: KeyAction.cascade)();
  BlobColumn get image => blob()();

  @override
  Set<Column> get primaryKey => {eventId};
}

/// App settings and the student profile as key/value pairs (schema v2).
/// Not part of DATABASE_SCHEMA.md §2 — it holds preferences, not
/// academic data. Keys: see `SettingKeys` in database.dart.
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Notifications the app has scheduled (schema v3). Entries whose time has
/// passed are the "recent notifications" history; future entries mirror the
/// current reminder plan and are replaced whenever it changes, so a reminder
/// cancelled before firing never shows up as delivered.
@DataClassName('LoggedNotification')
class NotificationLog extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// The id the notification was scheduled with.
  IntColumn get notificationId => integer()();

  /// ReminderKind name: assignment | phase | exam | event | classSession | system
  TextColumn get kind => text()();
  TextColumn get title => text()();
  TextColumn get body => text()();
  IntColumn get fireAt => integer().map(epochMs)();

  /// When the thing itself happens (deadline, exam…); null for system ones.
  IntColumn get subjectAt => integer().nullable().map(epochMs)();

  /// Tap target payload, e.g. "course:3:1" or "event:2".
  TextColumn get target => text().nullable()();
}
