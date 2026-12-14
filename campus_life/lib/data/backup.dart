import 'dart:convert';

import 'package:drift/drift.dart';

import 'database.dart';

/// JSON backup and restore (DATABASE_SCHEMA.md §3, design SCR_09).
///
/// The payload follows the documented shape (semesters → courses →
/// sessions / assignments → checklist) and adds the remaining data so that
/// a restore is complete: exams and projects (phases → tasks) inside each
/// course, the campus events, and the user's settings. Dates are Unix epoch
/// milliseconds, as in the database.
abstract final class Backup {
  static const app = 'CampusLife';
  static const version = '1.0.0';

  /// Settings that belong to this install, not to the user's data: never
  /// exported, and a backup can't overwrite them. Theme and language stay
  /// as chosen on this phone; the profile and reminder settings travel.
  static const _deviceKeys = {
    'onboarding.done',
    'notif.asked',
    SettingKeys.themeMode,
    SettingKeys.locale,
  };

  /// [_deviceKeys], plus the app lock's PIN (`lock.*`): restoring a backup
  /// must never lock you out with a PIN from another phone.
  static bool isDeviceKey(String key) =>
      _deviceKeys.contains(key) || key.startsWith('lock.');

  /// "campuslife-backup-2026-12-01.json"
  static String fileName(DateTime now) {
    String two(int n) => n.toString().padLeft(2, '0');
    return 'campuslife-backup-${now.year}-${two(now.month)}-${two(now.day)}.json';
  }

  // ───────────────────────── Export ─────────────────────────

  static Future<Map<String, Object?>> export(
    AppDatabase db, {
    DateTime? now,
  }) async {
    final ms = _ms;
    final allSemesters = await (db.select(
      db.semesters,
    )..orderBy([(s) => OrderingTerm.asc(s.id)])).get();
    final allCourses = await (db.select(
      db.courses,
    )..orderBy([(c) => OrderingTerm.asc(c.id)])).get();
    final sessions = await (db.select(
      db.timetableSessions,
    )..orderBy([(s) => OrderingTerm.asc(s.id)])).get();
    final assignments = await (db.select(
      db.assignments,
    )..orderBy([(a) => OrderingTerm.asc(a.id)])).get();
    final checklist =
        await (db.select(db.checklistItems)..orderBy([
              (c) => OrderingTerm.asc(c.sortOrder),
              (c) => OrderingTerm.asc(c.id),
            ]))
            .get();
    final exams = await (db.select(
      db.exams,
    )..orderBy([(e) => OrderingTerm.asc(e.examDate)])).get();
    final projects = await (db.select(
      db.projects,
    )..orderBy([(p) => OrderingTerm.asc(p.id)])).get();
    final phases = await (db.select(
      db.projectPhases,
    )..orderBy([(p) => OrderingTerm.asc(p.phaseNumber)])).get();
    final tasks = await (db.select(
      db.projectTasks,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    final events = await (db.select(
      db.events,
    )..orderBy([(e) => OrderingTerm.asc(e.eventDate)])).get();
    final extensions =
        await (db.select(db.deadlineExtensions)..orderBy([
              (e) => OrderingTerm.asc(e.createdAt),
              (e) => OrderingTerm.asc(e.id),
            ]))
            .get();
    final posters = {
      for (final p in await db.select(db.eventPosters).get())
        p.eventId: p.image,
    };
    final settings = await db.getAllSettings();

    Map<String, Object?> course(Course c) => {
      'id': c.id,
      'title': c.title,
      'code': c.code,
      'instructor': c.instructor,
      'credits': c.credits,
      'colorHex': c.colorHex,
      'defaultRoom': c.defaultRoom,
      'createdAt': ms(c.createdAt),
      'sessions': [
        for (final s in sessions.where((s) => s.courseId == c.id))
          {
            'dayOfWeek': s.dayOfWeek,
            'startTime': s.startTime,
            'endTime': s.endTime,
            'classroom': s.classroom,
            'repeatWeekly': s.repeatWeekly,
          },
      ],
      'assignments': [
        for (final a in assignments.where((a) => a.courseId == c.id))
          {
            'title': a.title,
            'description': a.description,
            'originalDeadline': ms(a.originalDeadline),
            'extendedDeadline': ms(a.extendedDeadline),
            'extensionReason': a.extensionReason,
            'isCompleted': a.isCompleted,
            'createdAt': ms(a.createdAt),
            'checklist': [
              for (final i in checklist.where((i) => i.assignmentId == a.id))
                {'title': i.title, 'isDone': i.isDone},
            ],
            'extensions': [
              for (final x in extensions.where((x) => x.assignmentId == a.id))
                {
                  'previousDeadline': ms(x.previousDeadline),
                  'newDeadline': ms(x.newDeadline),
                  'reason': x.reason,
                  'createdAt': ms(x.createdAt),
                },
            ],
          },
      ],
      'exams': [
        for (final e in exams.where((e) => e.courseId == c.id))
          {
            'examType': e.examType,
            'title': e.title,
            'description': e.description,
            'examDate': ms(e.examDate),
            'classroom': e.classroom,
            'seatNumber': e.seatNumber,
            'topics': e.topics,
            'prepPercent': e.prepPercent,
          },
      ],
      'projects': [
        for (final p in projects.where((p) => p.courseId == c.id))
          {
            'title': p.title,
            'description': p.description,
            'createdAt': ms(p.createdAt),
            'phases': [
              for (final ph in phases.where((ph) => ph.projectId == p.id))
                {
                  'phaseNumber': ph.phaseNumber,
                  'title': ph.title,
                  'description': ph.description,
                  'deadline': ms(ph.deadline),
                  'isCompleted': ph.isCompleted,
                  'tasks': [
                    for (final t in tasks.where((t) => t.phaseId == ph.id))
                      {'title': t.title, 'isCompleted': t.isCompleted},
                  ],
                },
            ],
          },
      ],
    };

    return {
      'app': app,
      'version': version,
      'schemaVersion': db.schemaVersion,
      // Whole seconds, as in DATABASE_SCHEMA.md §3: "2026-11-09T12:02:28Z".
      'exportedAt': _isoSeconds(now ?? DateTime.now()),
      'semesters': [
        for (final s in allSemesters)
          {
            'id': s.id,
            'title': s.title,
            'startDate': ms(s.startDate),
            'endDate': ms(s.endDate),
            'isArchived': s.isArchived,
            'gpa': s.gpa,
            'totalCredits': s.totalCredits,
            'createdAt': ms(s.createdAt),
            'courses': [
              for (final c in allCourses.where((c) => c.semesterId == s.id))
                course(c),
            ],
          },
      ],
      'events': [
        for (final e in events)
          {
            'title': e.title,
            'category': e.category,
            'eventDate': ms(e.eventDate),
            'location': e.location,
            'hasReminder': e.hasReminder,
            'organizer': e.organizer,
            'description': e.description,
            // A JPEG of a few hundred KB (scaled down when picked).
            'poster': switch (posters[e.id]) {
              final image? => base64Encode(image),
              null => null,
            },
          },
      ],
      'settings': {
        for (final e in settings.entries)
          if (!isDeviceKey(e.key)) e.key: e.value,
      },
    };
  }

  /// [export] as indented JSON text, ready to save.
  static Future<String> exportJson(AppDatabase db, {DateTime? now}) async =>
      const JsonEncoder.withIndent('  ').convert(await export(db, now: now));

  static int? _ms(DateTime? d) => d?.millisecondsSinceEpoch;

  static String _isoSeconds(DateTime t) {
    final iso = t.toUtc().toIso8601String(); // …:28.573934Z
    return '${iso.substring(0, 19)}Z';
  }

  // ───────────────────────── Import ─────────────────────────

  /// Reads and checks a backup without touching the database. Throws a
  /// [BackupFormatException] when the text isn't a CampusLife backup.
  static BackupData parse(String text) {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw const BackupFormatException('not JSON');
    }
    if (decoded is! Map<String, Object?> || decoded['app'] != app) {
      throw const BackupFormatException('not a CampusLife backup');
    }
    try {
      return BackupData._(_Reader(decoded));
    } on BackupFormatException {
      rethrow;
    } on TypeError catch (e) {
      throw BackupFormatException('unexpected value ($e)');
    }
  }

  /// Replaces all academic data with [data] in one transaction: if anything
  /// fails, the current data is kept. Settings from the backup are merged
  /// into the current ones. Old notification history stays, but no longer
  /// links to items (their ids change).
  static Future<void> restore(AppDatabase db, BackupData data) =>
      db.transaction(() async {
        // Children first, so this works even without foreign-key cascades.
        for (final table in <TableInfo>[
          db.eventPosters,
          db.deadlineExtensions,
          db.projectTasks,
          db.projectPhases,
          db.projects,
          db.exams,
          db.checklistItems,
          db.assignments,
          db.timetableSessions,
          db.courses,
          db.semesters,
          db.events,
        ]) {
          await db.delete(table).go();
        }
        await db
            .update(db.notificationLog)
            .write(const NotificationLogCompanion(target: Value(null)));

        for (final s in data.semesters) {
          final semesterId = await db.into(db.semesters).insert(s.row);
          for (final c in s.courses) {
            final courseId = await db
                .into(db.courses)
                .insert(c.row.copyWith(semesterId: Value(semesterId)));
            for (final session in c.sessions) {
              await db
                  .into(db.timetableSessions)
                  .insert(session.copyWith(courseId: Value(courseId)));
            }
            for (final a in c.assignments) {
              final assignmentId = await db
                  .into(db.assignments)
                  .insert(a.row.copyWith(courseId: Value(courseId)));
              for (final (i, item) in a.checklist.indexed) {
                await db
                    .into(db.checklistItems)
                    .insert(
                      item.copyWith(
                        assignmentId: Value(assignmentId),
                        sortOrder: Value(i),
                      ),
                    );
              }
              for (final x in a.extensions) {
                await db
                    .into(db.deadlineExtensions)
                    .insert(x.copyWith(assignmentId: Value(assignmentId)));
              }
            }
            for (final e in c.exams) {
              await db
                  .into(db.exams)
                  .insert(e.copyWith(courseId: Value(courseId)));
            }
            for (final p in c.projects) {
              final projectId = await db
                  .into(db.projects)
                  .insert(p.row.copyWith(courseId: Value(courseId)));
              for (final ph in p.phases) {
                final phaseId = await db
                    .into(db.projectPhases)
                    .insert(ph.row.copyWith(projectId: Value(projectId)));
                for (final t in ph.tasks) {
                  await db
                      .into(db.projectTasks)
                      .insert(t.copyWith(phaseId: Value(phaseId)));
                }
              }
            }
          }
        }
        for (final e in data.events) {
          final eventId = await db.into(db.events).insert(e.row);
          if (e.poster != null) await db.setPoster(eventId, e.poster);
        }
        await db.setSettings(data.settings);
      });
}

class BackupFormatException implements Exception {
  const BackupFormatException(this.message);
  final String message;
  @override
  String toString() => 'BackupFormatException: $message';
}

/// A parsed, validated backup.
class BackupData {
  BackupData._(_Reader r)
    : exportedAt = DateTime.tryParse(r.optString('exportedAt') ?? ''),
      semesters = [for (final s in r.list('semesters')) BackupSemester._(s)],
      events = [for (final e in r.optList('events')) BackupEvent._(e)],
      settings = {
        for (final e in r.optMap('settings').entries)
          if (!Backup.isDeviceKey(e.key) && e.value is String)
            e.key: e.value as String,
      };

  final DateTime? exportedAt;
  final List<BackupSemester> semesters;
  final List<BackupEvent> events;
  final Map<String, String> settings;

  int get courseCount => semesters.fold(0, (n, s) => n + s.courses.length);
  int get assignmentCount => semesters.fold(
    0,
    (n, s) => n + s.courses.fold(0, (m, c) => m + c.assignments.length),
  );
}

class BackupSemester {
  BackupSemester._(_Reader r)
    : row = SemestersCompanion.insert(
        title: r.string('title'),
        startDate: r.date('startDate'),
        endDate: r.date('endDate'),
        isArchived: Value(r.optBool('isArchived') ?? false),
        gpa: Value(r.optDouble('gpa')),
        totalCredits: Value(r.optInt('totalCredits') ?? 0),
        createdAt: r.optDate('createdAt') ?? r.date('startDate'),
      ),
      courses = [for (final c in r.optList('courses')) BackupCourse._(c)];
  final SemestersCompanion row;
  final List<BackupCourse> courses;
}

class BackupCourse {
  BackupCourse._(_Reader r)
    : row = CoursesCompanion.insert(
        semesterId: 0, // set on insert
        title: r.string('title'),
        code: r.optString('code') ?? '',
        instructor: r.optString('instructor') ?? '',
        credits: Value(r.optInt('credits') ?? 3),
        colorHex: r.optString('colorHex') ?? '#2563EB',
        defaultRoom: Value(r.optString('defaultRoom')),
        createdAt: r.optDate('createdAt') ?? DateTime.now(),
      ),
      sessions = [
        for (final s in r.optList('sessions'))
          TimetableSessionsCompanion.insert(
            courseId: 0,
            dayOfWeek: s.int_('dayOfWeek'),
            startTime: s.string('startTime'),
            endTime: s.string('endTime'),
            classroom: s.optString('classroom') ?? '',
            repeatWeekly: Value(s.optBool('repeatWeekly') ?? true),
          ),
      ],
      assignments = [
        for (final a in r.optList('assignments')) BackupAssignment._(a),
      ],
      exams = [
        for (final e in r.optList('exams'))
          ExamsCompanion.insert(
            courseId: 0,
            examType: e.string('examType'),
            title: Value(e.optString('title')),
            description: Value(e.optString('description')),
            examDate: e.date('examDate'),
            classroom: e.optString('classroom') ?? '',
            seatNumber: Value(e.optString('seatNumber')),
            topics: Value(e.optString('topics')),
            prepPercent: Value(e.optInt('prepPercent') ?? 0),
          ),
      ],
      projects = [for (final p in r.optList('projects')) BackupProject._(p)];
  final CoursesCompanion row;
  final List<TimetableSessionsCompanion> sessions;
  final List<BackupAssignment> assignments;
  final List<ExamsCompanion> exams;
  final List<BackupProject> projects;
}

class BackupEvent {
  BackupEvent._(_Reader r)
    : row = EventsCompanion.insert(
        title: r.string('title'),
        category: r.string('category'),
        eventDate: r.date('eventDate'),
        location: r.optString('location') ?? '',
        hasReminder: Value(r.optBool('hasReminder') ?? false),
        organizer: Value(r.optString('organizer')),
        description: Value(r.optString('description')),
      ),
      poster = r.optBytes('poster');
  final EventsCompanion row;
  final Uint8List? poster;
}

class BackupAssignment {
  BackupAssignment._(_Reader r)
    : row = AssignmentsCompanion.insert(
        courseId: 0,
        title: r.string('title'),
        description: Value(r.optString('description')),
        originalDeadline: r.date('originalDeadline'),
        extendedDeadline: Value(r.optDate('extendedDeadline')),
        extensionReason: Value(r.optString('extensionReason')),
        isCompleted: Value(r.optBool('isCompleted') ?? false),
        createdAt: r.optDate('createdAt') ?? DateTime.now(),
      ),
      checklist = [
        for (final i in r.optList('checklist'))
          ChecklistItemsCompanion.insert(
            assignmentId: 0,
            title: i.string('title'),
            isDone: Value(i.optBool('isDone') ?? false),
          ),
      ],
      extensions = _extensions(r);

  final AssignmentsCompanion row;
  final List<ChecklistItemsCompanion> checklist;
  final List<DeadlineExtensionsCompanion> extensions;

  /// The extension history. Backups from before schema v4 only have the
  /// latest extension: it becomes the one history entry, as in the
  /// database migration.
  static List<DeadlineExtensionsCompanion> _extensions(_Reader r) {
    final list = r.optList('extensions');
    if (list.isNotEmpty) {
      return [
        for (final x in list)
          DeadlineExtensionsCompanion.insert(
            assignmentId: 0,
            previousDeadline: x.date('previousDeadline'),
            newDeadline: x.date('newDeadline'),
            reason: Value(x.optString('reason')),
            createdAt: x.optDate('createdAt') ?? x.date('newDeadline'),
          ),
      ];
    }
    final extended = r.optDate('extendedDeadline');
    if (extended == null) return const [];
    return [
      DeadlineExtensionsCompanion.insert(
        assignmentId: 0,
        previousDeadline: r.date('originalDeadline'),
        newDeadline: extended,
        reason: Value(r.optString('extensionReason')),
        createdAt: r.optDate('createdAt') ?? extended,
      ),
    ];
  }
}

class BackupProject {
  BackupProject._(_Reader r)
    : row = ProjectsCompanion.insert(
        courseId: 0,
        title: r.string('title'),
        description: Value(r.optString('description')),
        createdAt: r.optDate('createdAt') ?? DateTime.now(),
      ),
      phases = [for (final p in r.optList('phases')) BackupPhase._(p)];
  final ProjectsCompanion row;
  final List<BackupPhase> phases;
}

class BackupPhase {
  BackupPhase._(_Reader r)
    : row = ProjectPhasesCompanion.insert(
        projectId: 0,
        phaseNumber: r.int_('phaseNumber'),
        title: r.string('title'),
        description: Value(r.optString('description')),
        deadline: r.date('deadline'),
        isCompleted: Value(r.optBool('isCompleted') ?? false),
      ),
      tasks = [
        for (final t in r.optList('tasks'))
          ProjectTasksCompanion.insert(
            phaseId: 0,
            title: t.string('title'),
            isCompleted: Value(t.optBool('isCompleted') ?? false),
          ),
      ];
  final ProjectPhasesCompanion row;
  final List<ProjectTasksCompanion> tasks;
}

/// Typed access to one JSON object, with errors that name the bad field.
class _Reader {
  _Reader(this._m);
  final Map<String, Object?> _m;

  Never _bad(String key) => throw BackupFormatException('bad "$key"');

  String string(String k) => optString(k) ?? _bad(k);

  /// Base64 bytes (an event poster).
  Uint8List? optBytes(String k) {
    final text = optString(k);
    if (text == null) return null;
    try {
      return base64Decode(text);
    } on FormatException {
      _bad(k);
    }
  }

  String? optString(String k) => switch (_m[k]) {
    null => null,
    final String v => v,
    _ => _bad(k),
  };

  int int_(String k) => optInt(k) ?? _bad(k);
  int? optInt(String k) => switch (_m[k]) {
    null => null,
    final num v when v == v.roundToDouble() => v.toInt(),
    _ => _bad(k),
  };

  double? optDouble(String k) => switch (_m[k]) {
    null => null,
    final num v => v.toDouble(),
    _ => _bad(k),
  };

  bool? optBool(String k) => switch (_m[k]) {
    null => null,
    final bool v => v,
    _ => _bad(k),
  };

  DateTime date(String k) => optDate(k) ?? _bad(k);
  DateTime? optDate(String k) => switch (optInt(k)) {
    null => null,
    final v => DateTime.fromMillisecondsSinceEpoch(v),
  };

  List<_Reader> list(String k) => _m[k] is List ? optList(k) : _bad(k);
  List<_Reader> optList(String k) => switch (_m[k]) {
    null => const [],
    final List v => [
      for (final item in v)
        item is Map<String, Object?> ? _Reader(item) : _bad(k),
    ],
    _ => _bad(k),
  };

  Map<String, Object?> optMap(String k) => switch (_m[k]) {
    null => const {},
    final Map<String, Object?> v => v,
    _ => _bad(k),
  };
}
