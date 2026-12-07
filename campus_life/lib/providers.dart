import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/database.dart';
import 'domain/agenda.dart';
import 'domain/reminders.dart';
import 'services/backup_files.dart';
import 'services/notifications.dart';
import 'services/reminder_sync.dart';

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

final archivedSemestersProvider = StreamProvider<List<Semester>>(
  (ref) => ref.watch(databaseProvider).watchArchivedSemesters(),
);

final courseCountsProvider = StreamProvider<Map<int, int>>(
  (ref) => ref.watch(databaseProvider).watchCourseCounts(),
);

/// Courses of any semester (archived ones included).
final semesterCoursesProvider = StreamProvider.family<List<Course>, int>(
  (ref, semesterId) => ref.watch(databaseProvider).watchCourses(semesterId),
);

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

final projectsProvider = StreamProvider<List<ProjectWithCourse>>(
  (ref) => _forActiveSemester(ref, (db, id) => db.watchSemesterProjects(id)),
);

final eventsProvider = StreamProvider<List<Event>>(
  (ref) => ref.watch(databaseProvider).watchEvents(),
);

// ───────────────────────── Settings ─────────────────────────

/// Settings read from the database before the first frame (see `main`), so
/// the app starts in the saved theme and language. Empty in tests.
final initialSettingsProvider = Provider<Map<String, String>>((_) => const {});

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() =>
      switch (ref.read(initialSettingsProvider)[SettingKeys.themeMode]) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  void set(ThemeMode mode) {
    state = mode;
    ref.read(databaseProvider).setSetting(SettingKeys.themeMode, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class LocaleNotifier extends Notifier<Locale> {
  @override
  Locale build() =>
      Locale(ref.read(initialSettingsProvider)[SettingKeys.locale] ?? 'fa');

  void set(Locale locale) {
    state = locale;
    ref
        .read(databaseProvider)
        .setSetting(SettingKeys.locale, locale.languageCode);
  }
}

final localeProvider = NotifierProvider<LocaleNotifier, Locale>(
  LocaleNotifier.new,
);

/// First day of the week in calendars and the timetable, as a Persian day
/// number (1 = Saturday, 2 = Sunday, 3 = Monday). Display only: stored
/// sessions keep 1 = Saturday … 7 = Friday.
enum WeekStart {
  saturday(1, 'sat'),
  sunday(2, 'sun'),
  monday(3, 'mon');

  const WeekStart(this.firstDay, this.key);
  final int firstDay;
  final String key;

  static WeekStart parse(String? key) => WeekStart.values.firstWhere(
    (w) => w.key == key,
    orElse: () => WeekStart.saturday,
  );
}

final weekStartProvider = Provider<WeekStart>((ref) {
  final Map<String, String> settings =
      ref.watch(settingsProvider).value ?? ref.read(initialSettingsProvider);
  return WeekStart.parse(settings[SettingKeys.weekStart]);
});

Future<void> saveWeekStart(WidgetRef ref, WeekStart w) => ref
    .read(databaseProvider)
    .setSetting(SettingKeys.weekStart, w == WeekStart.saturday ? null : w.key);

/// Whether the first-launch onboarding has been completed or skipped.
class OnboardingNotifier extends Notifier<bool> {
  static const key = 'onboarding.done';

  @override
  bool build() => ref.read(initialSettingsProvider)[key] == 'true';

  Future<void> complete() async {
    state = true;
    await ref.read(databaseProvider).setSetting(key, 'true');
  }
}

final onboardingDoneProvider = NotifierProvider<OnboardingNotifier, bool>(
  OnboardingNotifier.new,
);

// ───────────────────────── Profile ─────────────────────────

class StudentProfile {
  const StudentProfile({
    this.name,
    this.studentNumber,
    this.major,
    this.faculty,
  });

  factory StudentProfile.fromSettings(Map<String, String> s) => StudentProfile(
    name: s[SettingKeys.name],
    studentNumber: s[SettingKeys.studentNumber],
    major: s[SettingKeys.major],
    faculty: s[SettingKeys.faculty],
  );

  final String? name;
  final String? studentNumber;
  final String? major;
  final String? faculty;

  bool get isEmpty =>
      name == null && studentNumber == null && major == null && faculty == null;

  /// "Hossein" from "Hossein Ahmadi" — for the dashboard greeting.
  String? get firstName => name?.trim().split(RegExp(r'\s+')).first;

  /// Up to two initials for the avatar: "Hossein Ahmadi" → "HA".
  String get initials {
    final parts = (name ?? '').trim().split(RegExp(r'\s+'))
      ..removeWhere((p) => p.isEmpty);
    if (parts.isEmpty) return '';
    final letters = [for (final p in parts.take(2)) p.characters.first];
    // Persian letters would join into one glyph; a zero-width non-joiner
    // keeps them as separate letters.
    final isLatin = RegExp(r'^[A-Za-z]').hasMatch(letters.first);
    return letters.join(isLatin ? '' : '\u200c').toUpperCase();
  }

  Map<String, String?> toSettings() => {
    SettingKeys.name: name,
    SettingKeys.studentNumber: studentNumber,
    SettingKeys.major: major,
    SettingKeys.faculty: faculty,
  };
}

/// All rows of app_settings, live.
final settingsProvider = StreamProvider<Map<String, String>>(
  (ref) => ref.watch(databaseProvider).watchAllSettings(),
);

final profileProvider = Provider<AsyncValue<StudentProfile>>(
  (ref) => ref.watch(settingsProvider).whenData(StudentProfile.fromSettings),
);

/// The profile photo (a small JPEG, kept base64 in app_settings so backups
/// include it). Decoded only when it changes, so the image doesn't reload.
final profilePhotoProvider = Provider<Uint8List?>((ref) {
  final text = ref.watch(
    settingsProvider.select((s) => s.value?[SettingKeys.photo]),
  );
  if (text == null) return null;
  try {
    return base64Decode(text);
  } on FormatException {
    return null;
  }
});

/// Profile photos are small: the avatar is at most ~90 px.
const profilePhotoMaxSide = 512;

// ───────────────────────── Notifications ─────────────────────────

/// The real plugin is installed in `main`; tests and tools get a no-op.
final notificationGatewayProvider = Provider<NotificationGateway>(
  (_) => const NoopNotificationGateway(),
);

/// Shows the system notification-permission prompt once (Android 13+/iOS).
Future<void> requestNotificationPermissionOnce(
  AppDatabase db,
  NotificationGateway gateway,
) async {
  const key = 'notif.asked';
  if ((await db.getAllSettings())[key] != null) return;
  await db.setSetting(key, 'true');
  try {
    await gateway.requestPermission();
  } catch (e) {
    debugPrint('Notification permission request failed: $e');
  }
}

final reminderSyncProvider = Provider<ReminderSync>(
  (ref) => ReminderSync(
    ref.watch(databaseProvider),
    ref.watch(notificationGatewayProvider),
  ),
);

final reminderSettingsProvider = Provider<ReminderSettings>(
  (ref) => ReminderSettings.fromSettings(
    ref.watch(settingsProvider).value ?? ref.read(initialSettingsProvider),
  ),
);

Future<void> saveReminderSettings(WidgetRef ref, ReminderSettings settings) =>
    ref.read(databaseProvider).setSettings(settings.toSettings());

final notificationLogProvider = StreamProvider<List<LoggedNotification>>(
  (ref) => ref.watch(databaseProvider).watchNotificationLog(),
);

/// Whether notifications / exact alarms are allowed. Invalidate it after
/// asking the user so the UI refreshes.
final notificationPermissionsProvider =
    FutureProvider<({bool allowed, bool exact})>((ref) async {
      final gateway = ref.watch(notificationGatewayProvider);
      return (
        allowed: await gateway.notificationsAllowed(),
        exact: await gateway.canScheduleExact(),
      );
    });

/// Keeps scheduled notifications in step with the data: whenever anything
/// that affects reminders changes, it re-plans and reschedules everything
/// (batched — 1 s after the last change). Kept alive by the app root.
final reminderSchedulerProvider = Provider<void>((ref) {
  final semester = ref.watch(activeSemesterProvider);
  final sessions = ref.watch(sessionsProvider);
  final assignments = ref.watch(assignmentsProvider);
  final phases = ref.watch(phasesProvider);
  final exams = ref.watch(examsProvider);
  final events = ref.watch(eventsProvider);
  final settings = ref.watch(reminderSettingsProvider);
  final language = ref.watch(localeProvider).languageCode;

  // Wait until everything has loaded once, so a half-loaded state never
  // cancels reminders.
  final all = [semester, sessions, assignments, phases, exams, events];
  if (all.any((v) => !v.hasValue)) return;

  final timer = Timer(const Duration(seconds: 1), () async {
    try {
      await ref
          .read(reminderSyncProvider)
          .sync(
            source: AgendaSource(
              semester: semester.value,
              sessions: sessions.value!,
              assignments: assignments.value!,
              phases: phases.value!,
              exams: exams.value!,
              events: events.value!,
            ),
            settings: settings,
            languageCode: language,
          );
    } catch (e) {
      debugPrint('Reminder sync failed: $e');
    }
  });
  ref.onDispose(timer.cancel);
});

// ───────────────────────── Data management ─────────────────────────

final dataStatsProvider = StreamProvider<DataStats>(
  (ref) => ref.watch(databaseProvider).watchDataStats(),
);

/// Saving/opening backup files; tests replace it with a fake.
final backupFilesProvider = Provider<BackupFiles>(
  (_) => const PlatformBackupFiles(),
);

/// Picking event posters and the profile photo; tests replace it with a fake.
final photoPickerProvider = Provider<PhotoPicker>(
  (_) => const PlatformPhotoPicker(),
);

/// An event's poster image, or null.
final eventPosterProvider = StreamProvider.family<Uint8List?, int>(
  (ref, eventId) => ref.watch(databaseProvider).watchPoster(eventId),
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

final extensionsProvider = StreamProvider.family<List<DeadlineExtension>, int>(
  (ref, assignmentId) =>
      ref.watch(databaseProvider).watchExtensions(assignmentId),
);

final courseProjectsProvider = StreamProvider.family<List<ProjectView>, int>(
  (ref, courseId) => ref.watch(databaseProvider).watchProjects(courseId),
);

final courseExamsProvider = StreamProvider.family<List<ExamWithCourse>, int>(
  (ref, courseId) => ref.watch(databaseProvider).watchExams(courseId: courseId),
);
