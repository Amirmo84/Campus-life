// Scratch screenshot harness for the UI redesign (not part of the suite).
// Run: flutter test test_shots --update-goldens
import 'dart:io';

import 'package:campus_life/core/utils/dates.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/main.dart';
import 'package:campus_life/providers.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _flutter = '/Users/amirmohammad/Downloads/flutter';
final _tag = Platform.environment['SHOT_TAG'] ?? 'after';

Future<void> _loadFonts() async {
  Future<ByteData> f(String p) async =>
      ByteData.sublistView(await File(p).readAsBytes());
  final vazir = FontLoader('Vazirmatn');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    vazir.addFont(f('assets/fonts/Vazirmatn-$w.ttf'));
  }
  await vazir.load();
  await (FontLoader('MaterialIcons')
        ..addFont(
          f('$_flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'),
        ))
      .load();
  await (FontLoader('packages/cupertino_icons/CupertinoIcons')
        ..addFont(
          f(
            '${Platform.environment['HOME']}/.pub-cache/hosted/pub.flutter-io.cn/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf',
          ),
        ))
      .load();
}

Future<void> _seed(AppDatabase db) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final sem = await db.startNewSemester(
    title: 'پاییز ۱۴۰۵',
    start: DateTime(2026, 9, 20),
    end: DateTime(2027, 1, 20),
  );
  final courses = <int>[];
  final data = [
    ('ساختمان داده', 'CE201', 'دکتر رضایی', '#2563EB'),
    ('سیستم‌عامل', 'CE305', 'دکتر کریمی', '#0D9488'),
    ('هوش مصنوعی', 'CE410', 'دکتر احمدی', '#7C3AED'),
    ('پایگاه داده', 'CE330', 'دکتر نوری', '#DB2777'),
  ];
  for (final (t, c, i, col) in data) {
    courses.add(
      await db.addCourse(
        CoursesCompanion.insert(
          semesterId: sem,
          title: t,
          code: c,
          instructor: i,
          colorHex: col,
          createdAt: DateTime(2026, 9, 20),
        ),
      ),
    );
  }
  final wd = Dates.persianWeekday(now);
  final slots = [('08:00', '09:30'), ('10:00', '11:30'), ('13:30', '15:00')];
  for (var k = 0; k < 3; k++) {
    await db.addSession(
      TimetableSessionsCompanion.insert(
        courseId: courses[k],
        dayOfWeek: wd,
        startTime: slots[k].$1,
        endTime: slots[k].$2,
        classroom: 'کلاس ${201 + k}',
      ),
    );
  }
  await db.addSession(
    TimetableSessionsCompanion.insert(
      courseId: courses[3],
      dayOfWeek: wd == 7 ? 1 : wd + 1,
      startTime: '10:00',
      endTime: '12:00',
      classroom: 'کلاس ۱۰۴',
    ),
  );
  final hw = [
    (0, 'پیاده‌سازی درخت AVL', 2),
    (1, 'شبیه‌سازی زمان‌بندی CPU', 5),
    (2, 'جست‌وجوی A*', -1),
    (3, 'طراحی ERD', 9),
  ];
  for (final (c, t, d) in hw) {
    await db.addAssignment(
      AssignmentsCompanion.insert(
        courseId: courses[c],
        title: t,
        originalDeadline: today.add(Duration(days: d, hours: 23, minutes: 59)),
        createdAt: today.subtract(const Duration(days: 7)),
      ),
      checklist: c == 0 ? ['درج', 'حذف', 'چرخش'] : const [],
    );
  }
  await db.addExam(
    ExamsCompanion.insert(
      courseId: courses[1],
      examType: 'midterm',
      examDate: today.add(const Duration(days: 6, hours: 9)),
      classroom: 'تالار ۲',
    ),
  );
  await db.addExam(
    ExamsCompanion.insert(
      courseId: courses[2],
      examType: 'quiz',
      examDate: today.add(const Duration(days: 3, hours: 10)),
      classroom: 'کلاس ۲۰۳',
    ),
  );
  await db.addEvent(
    EventsCompanion.insert(
      title: 'کارگاه فلاتر',
      category: 'workshop',
      eventDate: today.add(const Duration(days: 4, hours: 14)),
      location: 'سالن اجتماعات',
      description: const Value('آشنایی با ویجت‌ها'),
    ),
  );
  await db.setSettings({
    'profile.name': 'سارا احمدی',
    'profile.major': 'مهندسی کامپیوتر',
    'profile.student_number': '40112345',
  });
}

void main() {
  setUpAll(_loadFonts);

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 3; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
      await t.pump(const Duration(milliseconds: 600));
    }
  }

  Future<AppDatabase> boot(
    WidgetTester t, {
    String locale = 'fa',
    String theme = 'light',
    bool onboarded = true,
  }) async {
    t.view.physicalSize = const Size(1179, 2556) / 2;
    t.view.devicePixelRatio = 1.5;
    t.view.padding = const FakeViewPadding(top: 59 * 1.5, bottom: 34 * 1.5);
    addTearDown(t.view.reset);
    if (Platform.environment['SHOT_SOLID'] == '1') {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(highContrast: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    }
    final db = AppDatabase(NativeDatabase.memory());
    if (onboarded) await t.runAsync(() => _seed(db));
    final settings = {
      'onboarding.done': onboarded ? 'true' : 'false',
      'locale': locale,
      'theme_mode': theme,
    };
    final real = await t.runAsync(db.getAllSettings);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          initialSettingsProvider.overrideWithValue({...real!, ...settings}),
        ],
        child: const CampusLifeApp(),
      ),
    );
    await settle(t);
    return db;
  }

  Future<void> shot(WidgetTester t, String name) async {
    await settle(t);
    await expectLater(
      find.byType(CampusLifeApp),
      matchesGoldenFile('shots/${_tag}_$name.png'),
    );
  }

  Future<void> done(WidgetTester t, AppDatabase db) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    await db.close().timeout(const Duration(seconds: 2), onTimeout: () {});
  }

  Future<void> openTab(WidgetTester t, int i, String locale) async {
    const fa = ['خانه', 'برنامه', 'دروس', 'تقویم', 'پروفایل'];
    const en = ['Home', 'Timetable', 'Courses', 'Calendar', 'Profile'];
    await t.tap(find.text((locale == 'fa' ? fa : en)[i]).last);
    await settle(t);
  }

  for (final (locale, theme) in [('fa', 'light'), ('en', 'dark')]) {
    testWidgets('tabs $locale $theme', (t) async {
      final db = await boot(t, locale: locale, theme: theme);
      await shot(t, '${locale}_${theme}_0_home');
      for (var i = 1; i < 5; i++) {
        await openTab(t, i, locale);
        await shot(t, '${locale}_${theme}_${i}_tab');
      }
      await done(t, db);
    });
  }

  testWidgets('details fa', (t) async {
    final db = await boot(t);
    await openTab(t, 2, 'fa');
    await t.tap(find.text('ساختمان داده').first);
    await settle(t);
    await shot(t, 'fa_light_5_course');
    await t.tap(find.text('تمرین‌ها').first);
    await settle(t);
    await shot(t, 'fa_light_6_assignments');
    await done(t, db);
  });

  testWidgets('sheet en', (t) async {
    final db = await boot(t, locale: 'en');
    await openTab(t, 2, 'en');
    await t.tap(find.text('Add course'));
    await settle(t);
    await shot(t, 'en_light_7_sheet');
    await done(t, db);
  });

  Future<void> back(WidgetTester t) async {
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await settle(t);
  }

  testWidgets('pushed en', (t) async {
    final db = await boot(t, locale: 'en');
    await openTab(t, 4, 'en');
    for (final (label, name) in [
      ('Reminders & notifications', 'notif'),
      ('Semesters', 'semesters'),
      ('Data management', 'data'),
    ]) {
      await t.tap(find.text(label).first);
      await settle(t);
      await shot(t, 'en_light_p_$name');
      await back(t);
    }
    await openTab(t, 0, 'en');
    await t.tap(find.byTooltip('Search'));
    await settle(t);
    await t.enterText(find.byType(TextField).first, 'a');
    await settle(t);
    await shot(t, 'en_light_p_search');
    await back(t);
    await t.tap(find.text('Quick add'));
    await settle(t);
    await shot(t, 'en_light_p_quickadd');
    await back(t);
    await openTab(t, 3, 'en');
    await t.tap(find.byTooltip('Events'));
    await settle(t);
    await shot(t, 'en_light_p_events');
    await done(t, db);
  });

  testWidgets('dialog fa dark', (t) async {
    final db = await boot(t, theme: 'dark');
    await openTab(t, 2, 'fa');
    await t.tap(find.text('ساختمان داده').first);
    await settle(t);
    await t.tap(find.byType(PopupMenuButton<String>));
    await settle(t);
    await shot(t, 'fa_dark_p_menu');
    await t.tap(find.textContaining('حذف').last);
    await settle(t);
    await shot(t, 'fa_dark_p_alert');
    await done(t, db);
  });

  testWidgets('onboarding fa', (t) async {
    final db = await boot(t, onboarded: false);
    await shot(t, 'fa_light_p_onboarding');
    await done(t, db);
  });
}
