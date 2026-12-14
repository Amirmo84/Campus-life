import 'dart:convert';

import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/data/backup.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/providers.dart';
import 'package:campus_life/services/backup_files.dart';
import 'package:campus_life/ui/screens/data_management_screen.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fills [db] with one of everything.
Future<void> seed(AppDatabase db) async {
  final old = await db.startNewSemester(
    title: 'Spring 1405',
    start: DateTime(2026, 2, 1),
    end: DateTime(2026, 6, 30),
  );
  await db.startNewSemester(
    title: 'Fall 1405',
    start: DateTime(2026, 9, 1),
    end: DateTime(2027, 1, 20),
  );
  await db.archiveSemester(old, gpa: 17.9);
  final active = (await db.watchActiveSemester().first)!;

  final course = await db.addCourse(
    CoursesCompanion.insert(
      semesterId: active.id,
      title: 'Data Structures',
      code: 'CE204',
      instructor: 'Dr. Mohammadi',
      credits: const Value(3),
      colorHex: '#2563EB',
      defaultRoom: const Value('102'),
      createdAt: DateTime(2026, 9, 1),
    ),
  );
  await db.addSession(
    TimetableSessionsCompanion.insert(
      courseId: course,
      dayOfWeek: 1,
      startTime: '08:00',
      endTime: '10:00',
      classroom: '102',
    ),
  );
  final hw = await db.addAssignment(
    AssignmentsCompanion.insert(
      courseId: course,
      title: 'HW3: AVL trees',
      description: const Value('Rotations'),
      originalDeadline: DateTime(2026, 11, 10, 23, 59),
      createdAt: DateTime(2026, 10, 1),
    ),
    checklist: ['Q1', 'Q2', 'Q3'],
  );
  await db.extendDeadline(hw, DateTime(2026, 11, 13, 23, 59), 'Holiday');
  final q1 = (await db.watchChecklist(hw).first).first;
  await db.setChecklistDone(q1.id, true);
  await db.addExam(
    ExamsCompanion.insert(
      courseId: course,
      examType: 'midterm',
      examDate: DateTime(2026, 11, 20, 9),
      classroom: 'Hall A',
      seatNumber: const Value('42'),
      prepPercent: const Value(60),
    ),
  );
  final project = await db.addProject(courseId: course, title: 'Compiler');
  final phase = await db.addPhase(
    projectId: project,
    title: 'Lexer',
    deadline: DateTime(2026, 12, 1),
  );
  await db.addTask(phase, 'Tokens');
  await db.addEvent(
    EventsCompanion.insert(
      title: 'AI workshop',
      category: 'workshop',
      eventDate: DateTime(2026, 12, 5, 14),
      location: 'Auditorium',
      hasReminder: const Value(true),
    ),
  );
  await db.setSettings({
    SettingKeys.name: 'Sara Ahmadi',
    SettingKeys.locale: 'en',
    'onboarding.done': 'true',
  });
}

/// The export without the values that legitimately differ between two
/// databases holding the same data (ids, export time).
Object? comparable(Object? json) => switch (json) {
  final Map<String, Object?> m => {
    for (final e in m.entries)
      if (e.key != 'id' && e.key != 'exportedAt') e.key: comparable(e.value),
  },
  final List<Object?> l => [for (final v in l) comparable(v)],
  _ => json,
};

void main() {
  group('backup format', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    test(
      'export follows DATABASE_SCHEMA.md §3 and includes everything',
      () async {
        await seed(db);
        final json = jsonDecode(
          await Backup.exportJson(
            db,
            now: DateTime.utc(2026, 12, 1, 9, 5, 7, 573, 934),
          ),
        ) as Map<String, Object?>;
        expect(json['app'], 'CampusLife');
        expect(json['version'], '1.0.0');
        // Whole seconds, like the spec's example.
        expect(json['exportedAt'], '2026-12-01T09:05:07Z');

        final semesters = json['semesters'] as List;
        expect(semesters, hasLength(2));
        final fall = semesters.cast<Map>().firstWhere(
          (s) => s['title'] == 'Fall 1405',
        );
        expect(fall['isArchived'], false);
        expect(fall['startDate'], DateTime(2026, 9, 1).millisecondsSinceEpoch);
        final course = (fall['courses'] as List).single as Map;
        expect(course['code'], 'CE204');
        expect((course['sessions'] as List).single, {
          'dayOfWeek': 1,
          'startTime': '08:00',
          'endTime': '10:00',
          'classroom': '102',
          'repeatWeekly': true,
        });
        final hw = (course['assignments'] as List).single as Map;
        expect(
          hw['extendedDeadline'],
          DateTime(2026, 11, 13, 23, 59).millisecondsSinceEpoch,
        );
        expect(hw['checklist'], [
          {'title': 'Q1', 'isDone': true},
          {'title': 'Q2', 'isDone': false},
          {'title': 'Q3', 'isDone': false},
        ]);
        expect(((course['exams'] as List).single as Map)['seatNumber'], '42');
        final phase =
            (((course['projects'] as List).single as Map)['phases'] as List)
                    .single
                as Map;
        expect(phase['tasks'], [
          {'title': 'Tokens', 'isCompleted': false},
        ]);
        expect(
          ((json['events'] as List).single as Map)['title'],
          'AI workshop',
        );

        // Profile travels; this phone's onboarding flag and language don't.
        expect(json['settings'], {SettingKeys.name: 'Sara Ahmadi'});
      },
    );

    test('restore reproduces the exported data exactly', () async {
      await seed(db);
      final exported = await Backup.export(db);

      final other = AppDatabase(NativeDatabase.memory());
      addTearDown(other.close);
      await other.startNewSemester(
        title: 'To be replaced',
        start: DateTime(2025),
        end: DateTime(2025, 6),
      );
      await other.setSetting(SettingKeys.locale, 'fa');
      await Backup.restore(other, Backup.parse(jsonEncode(exported)));

      expect(comparable(await Backup.export(other)), comparable(exported));
      expect((await other.watchActiveSemester().first)!.title, 'Fall 1405');
      final settings = await other.getAllSettings();
      expect(settings[SettingKeys.name], 'Sara Ahmadi');
      expect(settings[SettingKeys.locale], 'fa'); // kept

      // Ids were remapped consistently: the assignment view still joins.
      final views = await other.watchAssignments(semesterId: 0).first;
      expect(views, isEmpty);
      final active = (await other.watchActiveSemester().first)!;
      final hw =
          (await other.watchAssignments(semesterId: active.id).first).single;
      expect(hw.course.code, 'CE204');
      expect(hw.checklistDone, 1);
      expect(hw.checklistTotal, 3);
    });

    test('the sample payload from DATABASE_SCHEMA.md restores', () async {
      const sample = '''
{
  "app": "CampusLife",
  "version": "1.0.0",
  "exportedAt": "2026-11-09T12:02:28Z",
  "semesters": [
    {
      "id": 1,
      "title": "نیم‌سال اول ۱۴۰۵-۱۴۰۶",
      "startDate": 1788739200000,
      "endDate": 1798761600000,
      "isArchived": false,
      "courses": [
        {
          "id": 1,
          "title": "ساختمان داده‌ها و الگوریتم‌ها",
          "code": "CE204",
          "instructor": "دکتر علیرضا محمدی",
          "credits": 3,
          "colorHex": "#2563EB",
          "sessions": [
            { "dayOfWeek": 1, "startTime": "08:00", "endTime": "10:00", "classroom": "۱۰۲ مهندسی" },
            { "dayOfWeek": 3, "startTime": "08:00", "endTime": "10:00", "classroom": "۱۰۲ مهندسی" }
          ],
          "assignments": [
            {
              "title": "تمرین ۳: درخت‌های AVL",
              "originalDeadline": 1794268799000,
              "extendedDeadline": 1794527999000,
              "isCompleted": false,
              "checklist": [
                { "title": "سوال ۱: درج و حذف در BST", "isDone": true },
                { "title": "سوال ۲: پیمایش‌های درخت", "isDone": true },
                { "title": "سوال ۳: پیاده‌سازی چرخش AVL", "isDone": false }
              ]
            }
          ]
        }
      ]
    }
  ]
}''';
      final data = Backup.parse(sample);
      expect(data.courseCount, 1);
      expect(data.assignmentCount, 1);
      expect(data.exportedAt, DateTime.utc(2026, 11, 9, 12, 2, 28));

      await Backup.restore(db, data);
      final stats = await db.watchDataStats().first;
      expect(
        (stats.semesters, stats.courses, stats.assignments, stats.events),
        (1, 1, 1, 0),
      );
      expect(stats.bytes, greaterThan(0));
      final active = (await db.watchActiveSemester().first)!;
      expect(await db.watchSessions(active.id).first, hasLength(2));
    });

    test('rejects files that are not a valid backup', () {
      for (final text in [
        'hello',
        '[]',
        '{"app": "Other", "semesters": []}',
        '{"app": "CampusLife"}',
        '{"app": "CampusLife", "semesters": [{"title": 5}]}',
        '{"app": "CampusLife", "semesters": [{"title": "T", '
            '"startDate": "yesterday", "endDate": 1}]}',
      ]) {
        expect(
          () => Backup.parse(text),
          throwsA(isA<BackupFormatException>()),
          reason: text,
        );
      }
    });

    test('a failing restore keeps the current data', () async {
      await seed(db);
      final before = await Backup.export(db);
      // Valid JSON, but a credit value the CHECK constraint rejects.
      final bad = Backup.parse(
        jsonEncode({
          'app': 'CampusLife',
          'semesters': [
            {
              'title': 'Bad',
              'startDate': 0,
              'endDate': 1,
              'courses': [
                {'title': 'X', 'credits': 99},
              ],
            },
          ],
        }),
      );
      await expectLater(Backup.restore(db, bad), throwsA(anything));
      expect(comparable(await Backup.export(db)), comparable(before));
    });

    test('file name uses the date', () {
      expect(
        Backup.fileName(DateTime(2026, 3, 7)),
        'campuslife-backup-2026-03-07.json',
      );
    });
  });

  group('data management screen', () {
    late AppDatabase db;
    late _FakeFiles files;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      files = _FakeFiles();
    });
    tearDown(
      () => db.close().timeout(const Duration(seconds: 2), onTimeout: () {}),
    );

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
      }
    }

    for (final lang in ['fa', 'en']) {
      testWidgets('export, then restore over the current data ($lang)', (
        tester,
      ) async {
        final en = lang == 'en';
        await tester.runAsync(() => seed(db));
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              backupFilesProvider.overrideWithValue(files),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              locale: Locale(lang),
              supportedLocales: const [Locale('fa'), Locale('en')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: const DataManagementScreen(),
            ),
          ),
        );
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(
          find.textContaining(
            en ? '1 courses • 1 assignments' : '۱ درس • ۱ تمرین',
          ),
          findsOneWidget,
        );

        // Export.
        await tester.tap(
          find.text(en ? 'Download JSON file' : 'دریافت فایل JSON'),
        );
        await settle(tester);
        expect(files.savedName, startsWith('campuslife-backup-'));
        expect(
          find.text(en ? 'Backup saved' : 'فایل پشتیبان ذخیره شد'),
          findsOneWidget,
        );
        final log = await tester.runAsync(
          () => db.watchNotificationLog().first,
        );
        expect(
          log!.single.title,
          en ? 'Backup successful' : 'پشتیبان‌گیری موفق',
        );

        // Restore it over the current data: everything is replaced, not
        // added, so the counts stay the same.
        files.toOpen = files.savedContent;
        await tester.tap(
          find.text(en ? 'Choose JSON file' : 'انتخاب فایل JSON'),
        );
        await settle(tester);
        expect(
          find.text(en ? 'Restore this backup?' : 'بازیابی این پشتیبان؟'),
          findsOneWidget,
        );
        await tester.tap(find.text(en ? 'Restore' : 'بازیابی'));
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(
          find.textContaining(
            en ? '1 courses • 1 assignments' : '۱ درس • ۱ تمرین',
          ),
          findsOneWidget,
        );

        // An invalid file is refused without a dialog.
        files.toOpen = '{"app": "Something else"}';
        await tester.tap(
          find.text(en ? 'Choose JSON file' : 'انتخاب فایل JSON'),
        );
        await settle(tester);
        expect(
          find.text(
            en
                ? "This file isn't a valid CampusLife backup."
                : 'این فایل، پشتیبان معتبر CampusLife نیست.',
          ),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  });
}

class _FakeFiles implements BackupFiles {
  String? savedName;
  String? savedContent;
  String? toOpen;

  @override
  Future<bool> save(String fileName, String content) async {
    savedName = fileName;
    savedContent = content;
    return true;
  }

  @override
  Future<String?> open() async => toOpen;
}
