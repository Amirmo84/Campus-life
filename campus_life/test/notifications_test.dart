import 'dart:io';

import 'support/old_schema.dart';

import 'package:campus_life/core/l10n/strings.dart';
import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/domain/agenda.dart';
import 'package:campus_life/domain/reminders.dart';
import 'package:campus_life/providers.dart';
import 'package:campus_life/services/notifications.dart';
import 'package:campus_life/services/reminder_sync.dart';
import 'package:campus_life/ui/screens/notifications/notification_settings_screen.dart';
import 'package:campus_life/ui/screens/notifications/notifications_screen.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records what would have been sent to the notification system.
class FakeGateway extends NoopNotificationGateway {
  final scheduled =
      <int, ({DateTime at, String title, bool exact, String? payload})>{};
  int cancels = 0;
  int shown = 0;
  bool exactAllowed = true;

  @override
  Future<bool> canScheduleExact() async => exactAllowed;

  @override
  Future<void> cancelPending() async {
    cancels++;
    scheduled.clear();
  }

  @override
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required bool exact,
    required NotificationChannelText channel,
    String? payload,
  }) async =>
      scheduled[id] = (at: at, title: title, exact: exact, payload: payload);

  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required NotificationChannelText channel,
  }) async => shown++;
}

Course course(int id) => Course(
  id: id,
  semesterId: 1,
  title: 'Data Structures',
  code: 'CE204',
  instructor: 'Dr',
  credits: 3,
  colorHex: '#2563EB',
  createdAt: DateTime(2026, 9, 1),
);

AssignmentView assignment(
  int id,
  DateTime due, {
  DateTime? extended,
  bool done = false,
}) => AssignmentView(
  assignment: Assignment(
    id: id,
    courseId: 1,
    title: 'HW$id',
    originalDeadline: due,
    extendedDeadline: extended,
    isCompleted: done,
    createdAt: DateTime(2026, 11, 1),
  ),
  course: course(1),
  checklistTotal: 0,
  checklistDone: 0,
);

void main() {
  final en = S.forLanguage('en');
  final fa = S.forLanguage('fa');
  final now = DateTime(2026, 11, 29, 12); // Sunday noon

  group('planReminders', () {
    test('assignment: default lead (1 day) and 1 hour before', () {
      final due = DateTime(2026, 12, 1, 23, 59);
      final plan = planReminders(
        AgendaSource(assignments: [assignment(5, due)]),
        const ReminderSettings(),
        now,
        en,
      );
      expect(plan.map((r) => r.fireAt), [
        DateTime(2026, 11, 30, 23, 59),
        DateTime(2026, 12, 1, 22, 59),
      ]);
      expect(plan.first.title, 'Due tomorrow at 23:59');
      expect(plan.last.title, 'Due today at 23:59');
      expect(
        plan.first.target,
        const ReminderTarget.course(1, CourseTab.assignments),
      );
      expect(plan.map((r) => r.id).toSet(), hasLength(2)); // distinct, stable
    });

    test('uses the extended deadline; skips completed and past reminders', () {
      final plan = planReminders(
        AgendaSource(
          assignments: [
            assignment(
              1,
              DateTime(2026, 11, 29, 20), // original: today
              extended: DateTime(2026, 12, 2, 20),
            ),
            assignment(2, DateTime(2026, 12, 3, 20), done: true),
            assignment(3, DateTime(2026, 11, 29, 12, 30)), // both slots past
          ],
        ),
        const ReminderSettings(),
        now,
        en,
      );
      expect(plan.map((r) => r.fireAt), [
        DateTime(2026, 12, 1, 20),
        DateTime(2026, 12, 2, 19),
      ]);
    });

    test('nothing beyond 14 days; at most 50 reminders', () {
      final far = planReminders(
        AgendaSource(assignments: [assignment(1, DateTime(2027, 1, 30))]),
        const ReminderSettings(),
        now,
        en,
      );
      expect(far, isEmpty);

      final many = planReminders(
        AgendaSource(
          assignments: [
            for (var i = 1; i <= 40; i++)
              assignment(i, DateTime(2026, 12, 5, 10 + i % 10, i)),
          ],
        ),
        const ReminderSettings(),
        now,
        en,
      );
      expect(many, hasLength(maxPendingReminders));
      expect(many.first.fireAt.isBefore(many.last.fireAt), isTrue);
    });

    test('exam: 3 days, 1 day and 08:00 that morning', () {
      final exam = Exam(
        id: 9,
        courseId: 1,
        examType: 'midterm',
        examDate: DateTime(2026, 12, 6, 10),
        classroom: 'Hall 2',
        prepPercent: 0,
      );
      final plan = planReminders(
        AgendaSource(exams: [(exam: exam, course: course(1))]),
        const ReminderSettings(),
        now,
        en,
      );
      expect(plan.map((r) => r.fireAt), [
        DateTime(2026, 12, 3, 10),
        DateTime(2026, 12, 5, 10),
        DateTime(2026, 12, 6, 8),
      ]);
      expect(plan.first.title, 'Midterm reminder');
      expect(plan.first.body, contains('Hall 2'));
    });

    test('events only with their reminder switch on', () {
      Event event(int id, bool reminder) => Event(
        id: id,
        title: 'Seminar $id',
        category: 'seminar',
        eventDate: DateTime(2026, 11, 30, 18),
        location: 'Hall',
        hasReminder: reminder,
      );
      final plan = planReminders(
        AgendaSource(events: [event(1, true), event(2, false)]),
        const ReminderSettings(),
        now,
        en,
      );
      expect(plan.single.title, 'Seminar 1');
      expect(plan.single.fireAt, DateTime(2026, 11, 30, 17));
      expect(plan.single.target, const ReminderTarget.event(1));
    });

    test(
      'classes: off by default; when on, 15 min before, within the semester',
      () {
        final semester = Semester(
          id: 1,
          title: 'Fall',
          startDate: DateTime(2026, 9, 1),
          endDate: DateTime(2026, 12, 5),
          isArchived: false,
          totalCredits: 3,
          createdAt: DateTime(2026, 9, 1),
        );
        final src = AgendaSource(
          semester: semester,
          sessions: [
            (
              session: const TimetableSession(
                id: 4,
                courseId: 1,
                dayOfWeek: 3, // Monday
                startTime: '08:00',
                endTime: '10:00',
                classroom: '102',
                repeatWeekly: true,
              ),
              course: course(1),
            ),
          ],
        );
        expect(planReminders(src, const ReminderSettings(), now, en), isEmpty);
        final plan = planReminders(
          src,
          const ReminderSettings(classes: true),
          now,
          en,
        );
        // Mondays 30 Nov (in semester); 7 Dec is after the semester ends.
        expect(plan.map((r) => r.fireAt), [DateTime(2026, 11, 30, 7, 45)]);
        expect(plan.single.title, 'Class in 15 minutes');
      },
    );

    test('everything off when reminders are disabled', () {
      expect(
        planReminders(
          AgendaSource(assignments: [assignment(1, DateTime(2026, 12, 1))]),
          const ReminderSettings(enabled: false),
          now,
          en,
        ),
        isEmpty,
      );
    });

    test('Persian texts', () {
      final plan = planReminders(
        AgendaSource(
          assignments: [assignment(5, DateTime(2026, 12, 1, 23, 59))],
        ),
        const ReminderSettings(),
        now,
        fa,
      );
      expect(plan.first.title, 'مهلت تحویل فردا ساعت ۲۳:۵۹');
    });

    test('targets and settings round-trip', () {
      for (final t in const [
        ReminderTarget.course(3, 1),
        ReminderTarget.event(7),
      ]) {
        expect(ReminderTarget.decode(t.encode()), t);
      }
      expect(ReminderTarget.decode('nonsense'), isNull);
      const custom = ReminderSettings(
        classes: true,
        exams: false,
        leadMinutes: 180,
      );
      final back = ReminderSettings.fromSettings(custom.toSettings());
      expect((back.classes, back.exams, back.leadMinutes), (true, false, 180));
    });
  });

  group('ReminderSync', () {
    late AppDatabase db;
    late FakeGateway gateway;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      gateway = FakeGateway();
    });
    tearDown(() => db.close());

    test('schedules the plan, then follows edits and completion', () async {
      final sync = ReminderSync(db, gateway);
      final due = DateTime(2026, 12, 1, 23, 59);
      await sync.sync(
        source: AgendaSource(assignments: [assignment(5, due)]),
        settings: const ReminderSettings(),
        languageCode: 'en',
        now: now,
      );
      expect(gateway.scheduled, hasLength(2));
      expect(gateway.scheduled.values.first.exact, isTrue);
      expect(await db.watchNotificationLog().first, hasLength(2));

      // Deadline moved: reminders move with it.
      await sync.sync(
        source: AgendaSource(
          assignments: [
            assignment(5, due, extended: due.add(const Duration(days: 2))),
          ],
        ),
        settings: const ReminderSettings(),
        languageCode: 'en',
        now: now,
      );
      expect(
        gateway.scheduled.values.map((v) => v.at).first,
        DateTime(2026, 12, 2, 23, 59),
      );

      // Completed: its reminders are cancelled and leave the log.
      await sync.sync(
        source: AgendaSource(assignments: [assignment(5, due, done: true)]),
        settings: const ReminderSettings(),
        languageCode: 'en',
        now: now,
      );
      expect(gateway.scheduled, isEmpty);
      expect(await db.watchNotificationLog().first, isEmpty);
    });

    test(
      'falls back to inexact timing without the exact-alarm permission',
      () async {
        gateway.exactAllowed = false;
        await ReminderSync(db, gateway).sync(
          source: AgendaSource(
            assignments: [assignment(5, DateTime(2026, 12, 1))],
          ),
          settings: const ReminderSettings(),
          languageCode: 'en',
          now: now,
        );
        expect(gateway.scheduled.values.every((v) => !v.exact), isTrue);
      },
    );

    test(
      'delivered entries stay as history; the test notification is logged',
      () async {
        await db.logNotification(
          NotificationLogCompanion.insert(
            notificationId: 1,
            kind: 'exam',
            title: 'Earlier',
            body: 'b',
            fireAt: now.subtract(const Duration(hours: 3)),
          ),
        );
        final sync = ReminderSync(db, gateway);
        await sync.sync(
          source: const AgendaSource(),
          settings: const ReminderSettings(),
          languageCode: 'en',
          now: now,
        );
        await sync.sendTest('en');
        final log = await db.watchNotificationLog().first;
        expect(
          log.map((n) => n.title),
          containsAll(['Earlier', 'CampusLife test notification']),
        );
        expect(gateway.shown, 1);
      },
    );
  });

  test('the screen lists one card per item: its next reminder', () {
    LoggedNotification n(int id, DateTime at) => LoggedNotification(
      id: id,
      notificationId: id,
      kind: 'exam',
      title: 't$id',
      body: 'b',
      fireAt: at,
    );
    // Exam row 9: three slots; exam row 10: one; one already delivered.
    final log = [
      n(30000900, DateTime(2026, 12, 3, 10)),
      n(30000901, DateTime(2026, 12, 5, 10)),
      n(30000902, DateTime(2026, 12, 6, 8)),
      n(30001000, DateTime(2026, 12, 2, 9)),
      n(30001100, DateTime(2026, 11, 28)),
    ];
    expect(nextReminderPerItem(log, now).map((e) => e.notificationId), [
      30001000,
      30000900,
    ]);
  });

  test('a v2 database upgrades to v3 and keeps settings', () async {
    final dir = Directory.systemTemp.createTempSync('campuslife_v3');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/db.sqlite');
    var db = AppDatabase(NativeDatabase(file));
    await db.setSetting(SettingKeys.locale, 'en');
    await downgradeToV3(db);
    await db.customStatement('DROP TABLE notification_log');
    await db.customStatement('PRAGMA user_version = 2');
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    expect(await db.getAllSettings(), {SettingKeys.locale: 'en'});
    await db.logNotification(
      NotificationLogCompanion.insert(
        notificationId: 1,
        kind: 'system',
        title: 't',
        body: 'b',
        fireAt: now,
      ),
    );
    expect(await db.watchNotificationLog().first, hasLength(1));
    await db.close();
  });

  group('screens', () {
    late AppDatabase db;
    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      final real = DateTime.now();
      Future<void> log(
        String kind,
        String title,
        Duration fireIn, {
        Duration? subjectIn,
        String? target,
      }) => db.logNotification(
        NotificationLogCompanion.insert(
          notificationId: title.hashCode,
          kind: kind,
          title: title,
          body: 'Data Structures • Room 102',
          fireAt: real.add(fireIn),
          subjectAt: Value(subjectIn == null ? null : real.add(subjectIn)),
          target: Value(target),
        ),
      );
      await log(
        'assignment',
        'Due tomorrow at 23:59',
        const Duration(hours: 5),
        subjectIn: const Duration(days: 1, hours: 2),
      );
      await log(
        'exam',
        'Midterm reminder',
        const Duration(days: 2),
        subjectIn: const Duration(days: 5),
      );
      await log('system', 'Backup saved', const Duration(days: -1));
    });
    tearDown(
      () => db.close().timeout(const Duration(seconds: 2), onTimeout: () {}),
    );

    Future<void> settle(WidgetTester tester) async {
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
    }

    Future<void> pump(
      WidgetTester tester,
      Widget home,
      String lang,
      (Size, double) phone,
    ) async {
      tester.view.physicalSize = phone.$1;
      tester.view.devicePixelRatio = phone.$2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: Locale(lang),
            supportedLocales: const [Locale('fa'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: home,
          ),
        ),
      );
      await settle(tester);
    }

    const phones = {
      '411dp': (Size(1080, 2400), 2.625),
      '360dp': (Size(1080, 2280), 3.0),
    };

    for (final MapEntry(key: phone, value: size) in phones.entries) {
      for (final lang in ['en', 'fa']) {
        testWidgets('notifications screen ($lang, $phone)', (tester) async {
          await pump(tester, const NotificationsScreen(), lang, size);
          final isEn = lang == 'en';
          expect(tester.takeException(), isNull);
          expect(find.text('Due tomorrow at 23:59'), findsOneWidget);
          expect(find.text('Midterm reminder'), findsOneWidget);
          expect(find.text('Backup saved'), findsOneWidget); // history
          expect(
            find.text(isEn ? '5 days left' : '۵ روز مانده'),
            findsOneWidget,
          );
          expect(find.text(isEn ? 'Yesterday' : 'دیروز'), findsOneWidget);
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
        });

        testWidgets('notification settings ($lang, $phone)', (tester) async {
          await pump(tester, const NotificationSettingsScreen(), lang, size);
          final isEn = lang == 'en';
          expect(tester.takeException(), isNull);
          // Turn class reminders on; it's saved to the database.
          await tester.tap(
            find.text(
              isEn ? 'Classes (15 minutes before)' : 'کلاس‌ها (۱۵ دقیقه قبل)',
            ),
          );
          await settle(tester);
          final saved = await tester.runAsync(db.getAllSettings);
          expect(ReminderSettings.fromSettings(saved!).classes, isTrue);
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
        });
      }
    }
  });
}
