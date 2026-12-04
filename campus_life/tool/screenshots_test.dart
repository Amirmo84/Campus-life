// Renders README screenshots of the real app with sample data.
//
//   cd campus_life
//   flutter test tool/screenshots_test.dart
//
// Output: ../docs/screenshots/*.png. Lives in tool/ (not test/) so the normal
// `flutter test` run doesn't include it. Widget tests don't load real fonts,
// so it loads the app's bundled Vazirmatn and Flutter's Material icons font.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:campus_life/services/app_lock.dart';
import 'package:campus_life/data/database.dart';
import 'package:campus_life/main.dart';
import 'package:campus_life/core/theme/app_theme.dart';
import 'package:campus_life/providers.dart';
import 'package:campus_life/ui/screens/onboarding/splash_screen.dart';
import 'package:campus_life/ui/widgets/date_picker.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const outDir = '../docs/screenshots';

/// Registers font files under [family] (several files = several weights).
Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    final bytes = File(path).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

/// A realistic semester around "now", so today's views have content.
Future<void> _seed(AppDatabase db) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  DateTime at(int days, int h, [int m = 0]) =>
      DateTime(today.year, today.month, today.day + days, h, m);
  int weekday(DateTime d) => ((d.weekday + 1) % 7) + 1; // 1 = Saturday

  final sem = await db.startNewSemester(
    title: 'نیم‌سال اول ۱۴۰۵-۱۴۰۶',
    start: today.subtract(const Duration(days: 60)),
    end: today.add(const Duration(days: 60)),
  );
  await (db.update(db.semesters)..where((s) => s.id.equals(sem))).write(
    const SemestersCompanion(gpa: Value(18.45)),
  );

  Future<int> course(
    String title,
    String code,
    String teacher,
    String color,
    String room,
    int credits,
  ) => db.addCourse(
    CoursesCompanion.insert(
      semesterId: sem,
      title: title,
      code: code,
      instructor: teacher,
      credits: Value(credits),
      colorHex: color,
      defaultRoom: Value(room),
      createdAt: today,
    ),
  );
  final ds = await course(
    'ساختمان داده‌ها و الگوریتم‌ها',
    'CE204',
    'دکتر محمدی',
    '#2563EB',
    'کلاس ۱۰۲',
    3,
  );
  final os = await course(
    'سیستم‌های عامل',
    'CE304',
    'دکتر حسینی',
    '#0D9488',
    'کلاس ۲۰۴',
    3,
  );
  final web = await course(
    'طراحی وب',
    'CE215',
    'دکتر رضایی',
    '#7C3AED',
    'سایت ۱',
    2,
  );
  final math = await course(
    'ریاضیات گسسته',
    'CE112',
    'دکتر کریمی',
    '#D97706',
    'کلاس ۳۰۱',
    3,
  );

  Future<void> session(int c, int day, String a, String b, String room) =>
      db.addSession(
        TimetableSessionsCompanion.insert(
          courseId: c,
          dayOfWeek: day,
          startTime: a,
          endTime: b,
          classroom: room,
        ),
      );
  final w = weekday(today);
  await session(ds, w, '08:00', '10:00', 'کلاس ۱۰۲');
  await session(os, w, '13:30', '15:30', 'کلاس ۲۰۴');
  await session(web, w % 7 + 1, '10:00', '12:00', 'سایت ۱');
  await session(math, (w + 1) % 7 + 1, '08:00', '10:00', 'کلاس ۳۰۱');

  final hw3 = await db.addAssignment(
    AssignmentsCompanion.insert(
      courseId: ds,
      title: 'تمرین ۳: درخت‌های AVL',
      originalDeadline: at(1, 23, 59),
      createdAt: today,
    ),
    checklist: [
      'سوال ۱: درج و حذف در BST',
      'سوال ۲: پیمایش‌های درخت',
      'سوال ۳: پیاده‌سازی چرخش AVL',
    ],
  );
  await db.extendDeadline(hw3, at(4, 23, 59), 'هماهنگی با استاد');
  final items = await db.watchChecklist(hw3).first;
  await db.setChecklistDone(items[0].id, true);
  await db.setChecklistDone(items[1].id, true);
  await db.addAssignment(
    AssignmentsCompanion.insert(
      courseId: web,
      title: 'تمرین ۲: صفحه‌آرایی با Flexbox',
      originalDeadline: at(0, 23, 59),
      createdAt: today,
    ),
  );
  await db.addAssignment(
    AssignmentsCompanion.insert(
      courseId: ds,
      title: 'تمرین ۴: هیپ و صف اولویت',
      originalDeadline: at(9, 23, 59),
      createdAt: today,
    ),
    checklist: ['سوال ۱', 'سوال ۲'],
  );
  final done = await db.addAssignment(
    AssignmentsCompanion.insert(
      courseId: ds,
      title: 'تمرین ۲: پشته و صف',
      originalDeadline: at(-6, 23, 59),
      createdAt: today,
    ),
  );
  await db.setAssignmentCompleted(done, true);

  await db.addExam(
    ExamsCompanion.insert(
      courseId: os,
      examType: 'midterm',
      examDate: at(5, 9),
      classroom: 'تالار ۲',
      seatNumber: const Value('۴۲'),
      topics: const Value('پردازه‌ها، زمان‌بندی، همگام‌سازی'),
      prepPercent: const Value(60),
    ),
  );
  await db.addExam(
    ExamsCompanion.insert(
      courseId: ds,
      examType: 'quiz',
      examDate: at(9, 10),
      classroom: 'کلاس ۱۰۲',
    ),
  );

  final p = await db.addProject(
    courseId: web,
    title: 'پروژه پایانی: فروشگاه آنلاین',
  );
  final ph1 = await db.addPhase(
    projectId: p,
    title: 'طراحی رابط کاربری',
    deadline: at(-3, 23, 59),
  );
  await db.setPhaseCompleted(ph1, true);
  final ph2 = await db.addPhase(
    projectId: p,
    title: 'پیاده‌سازی',
    deadline: at(3, 23, 59),
  );
  await db.addTask(ph2, 'صفحه محصولات');
  await db.addTask(ph2, 'سبد خرید');

  await db.addEvent(
    EventsCompanion.insert(
      title: 'سمینار هوش مصنوعی',
      category: 'seminar',
      eventDate: at(0, 18),
      location: 'تالار اصلی',
      hasReminder: const Value(true),
    ),
  );
}

void main() {
  setUpAll(() async {
    await _loadFont('Vazirmatn', [
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'])
        'assets/fonts/Vazirmatn-$w.ttf',
    ]);
    // `flutter test` sets FLUTTER_ROOT to the SDK it runs from.
    final flutterRoot = Platform.environment['FLUTTER_ROOT']!;
    await _loadFont('MaterialIcons', [
      '$flutterRoot/bin/cache/artifacts/material_fonts/'
          'MaterialIcons-Regular.otf',
    ]);
    Directory(outDir).createSync(recursive: true);
  });

  /// Pumps the full app, runs [navigate], and saves `<name>.png`.
  Future<void> shot(
    WidgetTester tester,
    String name, {
    String lang = 'fa',
    ThemeMode theme = ThemeMode.light,
    bool onboarded = true,
    bool locked = false,
    Future<void> Function(Future<void> Function() settle)? navigate,
  }) async {
    // Real shadows instead of the test framework's black outlines
    // (must be restored before the test ends).
    debugDisableShadows = false;
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() => _seed(db));
    // PIN 1234 with fingerprint, as in design SCR_Sup_06.
    final lock = <String, String>{
      if (locked) ...{
        LockKeys.salt: 's',
        LockKeys.pinHash: hashPin('1234', 's'),
        LockKeys.biometric: 'true',
      },
    };
    if (locked) await tester.runAsync(() => db.setSettings(lock));
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        initialSettingsProvider.overrideWithValue({
          if (onboarded) OnboardingNotifier.key: 'true',
          ...lock,
        }),
      ],
    );
    container.read(localeProvider.notifier).set(Locale(lang));
    container.read(themeModeProvider.notifier).set(theme);

    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: UncontrolledProviderScope(
          container: container,
          child: const CampusLifeApp(),
        ),
      ),
    );
    Future<void> settle() async {
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
    }

    await settle();
    if (navigate != null) await navigate(settle);

    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1.75 / 2.625 * 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$outDir/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });

    debugDisableShadows = true;
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    // Let drift's stream-close timers (scheduled by the dispose) fire.
    await tester.pump(const Duration(seconds: 1));
    // Bounded: drift may wait on stream queries that are still winding down.
    await tester.runAsync(
      () => db.close().timeout(const Duration(seconds: 2), onTimeout: () {}),
    );
  }

  testWidgets('dashboard', (t) => shot(t, 'dashboard'));

  testWidgets(
    'dashboard dark',
    (t) => shot(t, 'dashboard_dark', theme: ThemeMode.dark),
  );

  testWidgets('dashboard english', (t) => shot(t, 'dashboard_en', lang: 'en'));

  testWidgets(
    'course details',
    (t) => shot(
      t,
      'course_details',
      navigate: (settle) async {
        await t.tap(find.text('دروس').last);
        await settle();
        await t.tap(find.text('ساختمان داده‌ها و الگوریتم‌ها'));
        await settle();
        await t.tap(find.widgetWithText(Tab, 'تمرین‌ها'));
        await settle();
      },
    ),
  );

  testWidgets(
    'timetable',
    (t) => shot(
      t,
      'timetable',
      navigate: (settle) async {
        await t.tap(find.text('برنامه').last);
        await settle();
      },
    ),
  );

  testWidgets(
    'calendar',
    (t) => shot(
      t,
      'calendar',
      navigate: (settle) async {
        await t.tap(find.text('تقویم').last);
        await settle();
      },
    ),
  );

  testWidgets(
    'notifications',
    (t) => shot(
      t,
      'notifications',
      navigate: (settle) async {
        // Let the reminder scheduler (1 s debounce) fill the log.
        await t.pump(const Duration(seconds: 2));
        await settle();
        await t.tap(find.byIcon(Icons.notifications_outlined));
        await settle();
      },
    ),
  );

  testWidgets(
    'search',
    (t) => shot(
      t,
      'search',
      navigate: (settle) async {
        await t.tap(find.byIcon(Icons.search_rounded));
        await settle();
        await t.enterText(find.byType(TextField), 'AVL');
        await settle();
      },
    ),
  );

  testWidgets(
    'lock screen',
    (t) => shot(
      t,
      'lock',
      locked: true,
      navigate: (settle) async {
        for (final d in ['۲', '۵']) {
          await t.tap(find.text(d));
          await t.pump();
        }
        // Let the key's press highlight fade.
        await t.pump(const Duration(seconds: 1));
      },
    ),
  );

  testWidgets(
    'lock screen dark',
    (t) => shot(t, 'lock_dark', locked: true, theme: ThemeMode.dark),
  );

  testWidgets(
    'onboarding welcome',
    (t) => shot(t, 'onboarding_1', onboarded: false),
  );

  testWidgets(
    'onboarding language and theme',
    (t) => shot(
      t,
      'onboarding_2',
      onboarded: false,
      navigate: (settle) async {
        await t.tap(find.text('شروع'));
        await settle();
      },
    ),
  );

  for (final (name, mode, Widget home) in [
    ('splash', ThemeMode.light, const SplashScreen()),
    ('splash_dark', ThemeMode.dark, const SplashScreen()),
    (
      'date_picker',
      ThemeMode.light,
      Scaffold(
        backgroundColor: Colors.black54,
        body: Center(
          child: AppDatePickerDialog(
            initial: DateTime.now(),
            first: DateTime(2015),
            last: DateTime(2040),
          ),
        ),
      ),
    ),
  ]) {
    testWidgets(name, (tester) async {
      debugDisableShadows = false;
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: mode,
            locale: const Locale('fa'),
            supportedLocales: const [Locale('fa'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: home,
          ),
        ),
      );
      // The progress bar animates forever: render a fixed moment.
      await tester.runAsync(
        () => precacheImage(
          const AssetImage('assets/logo.png'),
          key.currentContext!,
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 1.75 / 2.625 * 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$outDir/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
      debugDisableShadows = true;
      await tester.pumpWidget(const SizedBox());
    });
  }
}
