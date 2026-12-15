import 'package:flutter/widgets.dart';

import '../../domain/assignment_status.dart';

/// Lightweight two-language string table. Persian (fa, RTL) is the default;
/// English (en, LTR) is the secondary language (Product Overview §10).
class S {
  const S._(this.isFa);
  final bool isFa;

  /// Strings for a language code, without a BuildContext (used when
  /// building notification texts in the background).
  factory S.forLanguage(String languageCode) => S._(languageCode == 'fa');

  static S of(BuildContext context) =>
      S._(Localizations.localeOf(context).languageCode == 'fa');

  String _t(String fa, String en) => isFa ? fa : en;

  // Navigation
  String get navHome => _t('خانه', 'Home');
  String get navTimetable => _t('برنامه', 'Timetable');
  String get navCourses => _t('دروس', 'Courses');
  String get navCalendar => _t('تقویم', 'Calendar');
  String get navProfile => _t('پروفایل', 'Profile');

  // Dashboard
  String get hello => _t('سلام', 'Hello');
  String get gpa => _t('معدل', 'GPA');
  String get currentCredits => _t('واحدهای جاری', 'Credits');
  String get activeAssignments => _t('تمرین‌های فعال', 'Active tasks');
  String get todayClasses => _t('کلاس‌های امروز', "Today's classes");
  String get noClassesToday => _t('امروز کلاسی ندارید', 'No classes today');
  String get deadlines => _t('مهلت‌ها و تکالیف', 'Deadlines & assignments');
  String get noDeadlines =>
      _t('تکلیف فعالی ثبت نشده است', 'No active assignments');
  String get upcomingExams => _t('امتحانات پیش‌رو', 'Upcoming exams');
  String get noExams => _t('امتحانی در پیش نیست', 'No upcoming exams');
  String get seeAll => _t('همه', 'See all');
  String credits(int n) => _t('$n واحد', '$n credits');
  String tasks(int n) => _t('$n تمرین', '$n tasks');
  String progress(int done, int total) =>
      _t('پیشرفت: $done از $total', 'Progress: $done of $total');
  String daysLeft(int n) =>
      n <= 0 ? _t('امروز', 'Today') : _t('$n روز مانده', '$n days left');

  /// The unit under a countdown figure.
  String daysUnit(int n) => n == 1 ? _t('روز', 'day') : _t('روز', 'days');

  // Empty state / semester
  String get welcomeTitle =>
      _t('به CampusLife خوش آمدید', 'Welcome to CampusLife');
  String get welcomeBody => _t(
    'برای شروع، نیم‌سال تحصیلی فعلی خود را ایجاد کنید. سپس دروس و برنامه هفتگی را اضافه کنید.',
    'Start by creating your current semester, then add your courses and weekly schedule.',
  );
  String get createSemester => _t('ایجاد نیم‌سال', 'Create semester');
  String get semesterTitle => _t('عنوان نیم‌سال', 'Semester title');
  String get semesterTitleHint =>
      _t('مثلاً نیم‌سال اول ۱۴۰۵-۱۴۰۶', 'e.g. Fall 2026');
  String get startDate => _t('تاریخ شروع', 'Start date');
  String get endDate => _t('تاریخ پایان', 'End date');

  // Courses
  String get courses => _t('دروس', 'Courses');
  String get addCourse => _t('افزودن درس', 'Add course');
  String get noCourses => _t('هنوز درسی اضافه نشده است', 'No courses yet');
  String get courseTitle => _t('نام درس', 'Course title');
  String get courseCode => _t('کد درس', 'Course code');
  String get instructor => _t('استاد', 'Instructor');
  String get room => _t('کلاس پیش‌فرض', 'Default room');
  String get creditsLabel => _t('تعداد واحد', 'Credits');
  String get color => _t('رنگ', 'Color');
  String get required => _t('الزامی', 'Required');

  // Common
  String get save => _t('ذخیره', 'Save');
  String get cancel => _t('انصراف', 'Cancel');
  String get ok => _t('تأیید', 'OK');

  // Profile / settings
  String get settings => _t('تنظیمات', 'Settings');
  String get theme => _t('پوسته ظاهری', 'Theme');
  String get themeLight => _t('روشن', 'Light');
  String get themeDark => _t('تاریک', 'Dark');
  String get themeSystem => _t('سیستم', 'System');
  String get language => _t('زبان و تقویم', 'Language & calendar');

  // Common actions
  String get edit => _t('ویرایش', 'Edit');
  String get delete => _t('حذف', 'Delete');
  String get add => _t('افزودن', 'Add');
  String get pickDate => _t('انتخاب تاریخ', 'Pick date');
  String get pickTime => _t('انتخاب زمان', 'Pick time');
  String get hourLabel => _t('ساعت', 'Hour');
  String get minuteLabel => _t('دقیقه', 'Minute');
  String get optional => _t('اختیاری', 'Optional');
  String deleteConfirm(String name) => _t(
    '«$name» حذف شود؟ این کار قابل بازگشت نیست.',
    'Delete "$name"? This cannot be undone.',
  );

  // Course details
  String get tabOverview => _t('نمای کلی', 'Overview');
  String get tabAssignments => _t('تمرین‌ها', 'Assignments');
  String get tabProjects => _t('پروژه‌ها', 'Projects');
  String get tabExams => _t('آزمون‌ها', 'Exams');
  String get editCourse => _t('ویرایش درس', 'Edit course');
  String get deleteCourse => _t('حذف درس', 'Delete course');
  String get courseInfo => _t('اطلاعات درس', 'Course info');
  String get weeklySessions => _t('جلسات هفتگی', 'Weekly sessions');
  String get noSessionsForCourse =>
      _t('جلسه‌ای برای این درس ثبت نشده است', 'No sessions for this course');
  String get summary => _t('خلاصه فعالیت‌ها', 'Activity summary');
  String get nextExam => _t('آزمون بعدی', 'Next exam');
  String activeOf(int active, int total) =>
      _t('$active فعال از $total', '$active active of $total');

  // Assignments
  String get addAssignment => _t('افزودن تمرین', 'Add assignment');
  String get editAssignment => _t('ویرایش تمرین', 'Edit assignment');
  String get assignmentTitle => _t('عنوان تمرین', 'Assignment title');
  String get assignmentTitleHint =>
      _t('مثلاً تمرین ۳: درخت‌های AVL', 'e.g. HW3: AVL trees');
  String get description => _t('توضیحات', 'Description');
  String get deadline => _t('مهلت تحویل', 'Deadline');
  String get noAssignments =>
      _t('هنوز تمرینی برای این درس ثبت نشده است', 'No assignments yet');
  String officialDeadline(String date) =>
      _t('مهلت رسمی: $date', 'Official deadline: $date');
  String extendedUntil(String date) =>
      _t('تمدید تا $date', 'Extended until $date');
  String checklistHeader(int done, int total) =>
      _t('چک‌لیست سوالات ($done از $total):', 'Checklist ($done of $total):');
  String get checklistInitialHint => _t(
    'سوالات یا مراحل، هر کدام در یک خط',
    'Questions or steps, one per line',
  );
  String get addChecklistItem => _t('افزودن سوال', 'Add question');
  String get markComplete => _t('تکمیل شد', 'Mark complete');
  String get reopen => _t('بازگشایی', 'Reopen');

  // Extend deadline sheet
  String get extendDeadline => _t('تمدید مهلت', 'Extend deadline');
  String get extendDeadlineTitle => _t('تمدید مهلت تحویل', 'Extend deadline');
  String newDeadline(String date) =>
      _t('مهلت جدید: $date', 'New deadline: $date');
  String originalDeadline(String date) =>
      _t('مهلت اولیه: $date', 'Original deadline: $date');
  String get newDeadlineLabel => _t('مهلت جدید', 'New deadline');
  String get extensionReason => _t('توضیحات', 'Reason');
  String get extensionReasonHint =>
      _t('مثلاً هماهنگی با استاد', 'e.g. agreed with the instructor');
  String get submitExtension => _t('ثبت تمدید', 'Save extension');
  String get newDeadlineMustBeLater => _t(
    'مهلت جدید باید بعد از مهلت اولیه باشد',
    'The new deadline must be after the original one',
  );

  // Projects
  String get addProject => _t('افزودن پروژه', 'Add project');
  String get editProject => _t('ویرایش پروژه', 'Edit project');
  String get projectTitle => _t('عنوان پروژه', 'Project title');
  String get noProjects =>
      _t('هنوز پروژه‌ای برای این درس ثبت نشده است', 'No projects yet');
  String get addPhase => _t('افزودن فاز', 'Add phase');
  String get editPhase => _t('ویرایش فاز', 'Edit phase');
  String get phaseTitle => _t('عنوان فاز', 'Phase title');
  String phaseN(int n) => _t('فاز $n', 'Phase $n');
  String get noPhases => _t('هنوز فازی تعریف نشده است', 'No phases yet');
  String get addTask => _t('افزودن وظیفه', 'Add task');
  String phasesProgress(int done, int total) =>
      _t('$done از $total فاز تکمیل شده', '$done of $total phases done');
  String tasksProgress(int done, int total) =>
      _t('$done از $total وظیفه', '$done of $total tasks');
  String get phaseDone => _t('فاز تکمیل شد', 'Phase done');

  // Exams
  String get addExam => _t('افزودن آزمون', 'Add exam');
  String get editExam => _t('ویرایش آزمون', 'Edit exam');
  String get examTypeLabel => _t('نوع ارزیابی', 'Type');
  String get examDate => _t('تاریخ و ساعت', 'Date & time');
  String get classroom => _t('محل برگزاری', 'Location');
  String get seatNumber => _t('شماره صندلی', 'Seat number');
  String get topics => _t('مباحث', 'Topics');
  String get topicsHint => _t('با ویرگول جدا کنید', 'Separate with commas');
  String get noExams2 =>
      _t('هنوز آزمونی برای این درس ثبت نشده است', 'No exams yet');
  String prep(int p) => _t('میزان آمادگی: $p٪', 'Preparation: $p%');
  String seat(String n) => _t('صندلی $n', 'Seat $n');
  String get past => _t('برگزار شده', 'Done');

  // Timetable
  String get timetableTitle => _t('برنامه هفتگی', 'Weekly timetable');
  String get addSession => _t('افزودن جلسه', 'Add session');
  String get editSession => _t('ویرایش جلسه', 'Edit session');
  String get course => _t('درس', 'Course');
  String get day => _t('روز', 'Day');
  String get daysHint => _t(
    'روزها (می‌توانید چند روز انتخاب کنید؛ ساعت برای همه یکسان است)',
    'Days (pick one or more; the time is the same for all)',
  );
  String get startTime => _t('شروع', 'Start');
  String get endTime => _t('پایان', 'End');
  String get repeatWeekly => _t('تکرار هفتگی', 'Repeats weekly');
  String get noSessionsOnDay =>
      _t('در این روز کلاسی ندارید', 'No classes on this day');
  String get addCourseFirst =>
      _t('ابتدا یک درس اضافه کنید', 'Add a course first');
  String get noSemesterYet => _t(
    'ابتدا نیم‌سال تحصیلی را از صفحه خانه ایجاد کنید',
    'Create a semester from the Home tab first',
  );
  String nowLine(String time) => _t('زمان جاری $time', 'Now $time');
  String get ongoing => _t('در حال برگزاری', 'In progress');
  String get clash => _t('تداخل', 'Clash');
  String clashWith(String course, String range) =>
      _t('تداخل با $course ($range)', 'Clashes with $course ($range)');
  String get endAfterStart => _t(
    'ساعت پایان باید بعد از شروع باشد',
    'End time must be after start time',
  );
  String get saveAnyway => _t('ذخیره با وجود تداخل', 'Save anyway');

  // Calendar
  String get calendarTitle => _t('تقویم دانشگاهی', 'Academic calendar');
  String get monthView => _t('ماهانه', 'Month');
  String get weekView => _t('هفتگی', 'Week');
  String get today => _t('امروز', 'Today');
  String agendaFor(String date) => _t('برنامه‌های $date', 'On $date');
  String get nothingOnDay =>
      _t('برنامه‌ای برای این روز ثبت نشده است', 'Nothing on this day');
  String get allCourses => _t('همه دروس', 'All courses');
  String get kindClass => _t('کلاس', 'Class');
  String get kindAssignment => _t('تمرین', 'Assignment');
  String get kindPhase => _t('فاز پروژه', 'Project phase');
  String get kindExam => _t('آزمون', 'Exam');
  String get kindEvent => _t('رویداد', 'Event');

  // Events
  String get events => _t('رویدادها', 'Events');
  String get addEvent => _t('افزودن رویداد', 'Add event');
  String get editEvent => _t('ویرایش رویداد', 'Edit event');
  String get eventTitle => _t('عنوان رویداد', 'Event title');
  String get eventTitleHint => _t('مثلاً سمینار هوش مصنوعی', 'e.g. AI seminar');
  String get category => _t('دسته‌بندی', 'Category');
  String get location => _t('مکان یا لینک', 'Location or link');
  String get organizer => _t('برگزارکننده', 'Organizer');
  String get eventDescriptionHint => _t(
    'برنامه، سخنران‌ها، نحوه ثبت‌نام…',
    'Programme, speakers, how to register…',
  );
  String get poster => _t('پوستر', 'Poster');
  String get addPoster => _t('افزودن پوستر', 'Add poster');
  String get changePoster => _t('تغییر', 'Change');
  String get removePoster => _t('حذف پوستر', 'Remove poster');
  String get addPhoto => _t('افزودن عکس', 'Add photo');
  String get changePhoto => _t('تغییر عکس', 'Change photo');
  String get removePhoto => _t('حذف عکس', 'Remove photo');
  String get profilePhoto => _t('عکس پروفایل', 'Profile photo');
  String get posterError =>
      _t('این فایل تصویر قابل خواندن نیست', "Couldn't read that image");
  String get reminder => _t('یادآور', 'Reminder');
  String get reminderHint => _t(
    'پیش از شروع رویداد اعلان دریافت کنید',
    'Get a notification before it starts',
  );
  String get noEvents => _t('هنوز رویدادی ثبت نشده است', 'No events yet');
  String get upcoming => _t('پیش‌رو', 'Upcoming');
  String get pastEvents => _t('گذشته', 'Past');
  String eventCategory(String c) => switch (c) {
    'academic' => _t('علمی', 'Academic'),
    'workshop' => _t('کارگاه', 'Workshop'),
    'seminar' => _t('سمینار', 'Seminar'),
    'cultural' => _t('فرهنگی', 'Cultural'),
    'sports' => _t('ورزشی', 'Sports'),
    'personal' => _t('شخصی', 'Personal'),
    _ => _t('سایر', 'Other'),
  };

  // Profile
  String get profileTitle => _t('پروفایل دانشجو', 'Student profile');
  String get profileSubtitle =>
      _t('حساب کاربری و تنظیمات', 'Account & settings');
  String get editProfile => _t('ویرایش پروفایل', 'Edit profile');
  String get addYourDetails =>
      _t('اطلاعات خود را وارد کنید', 'Add your details');
  String get addYourDetailsHint => _t(
    'نام، شماره دانشجویی و رشته‌تان را ثبت کنید',
    'Your name, student number and major',
  );
  String get fullName => _t('نام و نام خانوادگی', 'Full name');
  String get studentNumber => _t('شماره دانشجویی', 'Student number');
  String get major => _t('رشته', 'Major');
  String get faculty => _t('دانشکده', 'Faculty');
  String studentNumberLine(String n) =>
      _t('شماره دانشجویی: $n', 'Student no. $n');
  String gpaLine(String gpa) => _t('معدل $gpa', 'GPA $gpa');
  String get appearance => _t('ظاهر', 'Appearance');
  String helloName(String name) => _t('سلام، $name', 'Hello, $name');
  String get storedLocally => _t(
    'همه اطلاعات فقط روی همین دستگاه ذخیره می‌شود؛ بدون سرور و بدون ردیابی.',
    'Everything stays on this device — no server, no tracking.',
  );
  String get appVersion => _t('CampusLife نسخه ۱.۰.۰', 'CampusLife v1.0.0');

  // Data management (SCR_09)
  String get dataManagement => _t('مدیریت داده‌ها', 'Data management');
  String get dataManagementSubtitle =>
      _t('ذخیره‌سازی آفلاین', 'Offline storage');
  String get backupAndRestore =>
      _t('پشتیبان‌گیری و بازیابی', 'Backup & restore');
  String get localPrivacy => _t('حریم خصوصی محلی', 'Local privacy');
  String get localPrivacyBody => _t(
    'تمام داده‌ها روی گوشی شما ذخیره می‌شوند.',
    'All your data is stored on your phone.',
  );
  String get storageStatus => _t('وضعیت حافظه:', 'Storage:');
  String fileSize(int bytes) {
    if (bytes < 1024 * 1024) {
      final kb = (bytes / 1024).ceil();
      return _t('$kb کیلوبایت', '$kb KB');
    }
    final mb = (bytes / (1024 * 1024)).toStringAsFixed(1);
    return _t('$mb مگابایت', '$mb MB');
  }

  String storageLine(String size, int courses, int assignments) => _t(
    '$size • $courses درس • $assignments تمرین',
    '$size • $courses courses • $assignments assignments',
  );
  String get exportBackup => _t('خروجی پشتیبان:', 'Backup export:');
  String get exportBackupHint => _t(
    'همه نیم‌سال‌ها، دروس، تکالیف، امتحانات، پروژه‌ها، رویدادها و تنظیمات',
    'All semesters, courses, assignments, exams, projects, events and settings',
  );
  String get downloadJson => _t('دریافت فایل JSON', 'Download JSON file');
  String get restoreData => _t('بازیابی اطلاعات:', 'Restore data:');
  String get restoreDataHint => _t(
    'اطلاعات فعلی با محتوای فایل پشتیبان جایگزین می‌شود.',
    'Your current data is replaced by the backup.',
  );
  String get chooseJson => _t('انتخاب فایل JSON', 'Choose JSON file');
  String get backupSaved => _t('فایل پشتیبان ذخیره شد', 'Backup saved');
  String get backupSuccessTitle => _t('پشتیبان‌گیری موفق', 'Backup successful');
  String backupSuccessBody(String fileName) =>
      _t('فایل $fileName ذخیره شد.', '$fileName was saved.');
  String get restoreConfirmTitle =>
      _t('بازیابی این پشتیبان؟', 'Restore this backup?');
  String restoreConfirmBody(int semesters, int courses, int assignments) => _t(
    'این فایل شامل $semesters نیم‌سال، $courses درس و $assignments تمرین است. همه اطلاعات فعلی با آن جایگزین می‌شود و این کار قابل بازگشت نیست.',
    'This file has $semesters semesters, $courses courses and $assignments assignments. All current data will be replaced, and this can\'t be undone.',
  );
  String backupDate(String date) =>
      _t('تاریخ پشتیبان: $date', 'Backed up on $date');
  String get restore => _t('بازیابی', 'Restore');
  String get restoreSuccessTitle => _t('بازیابی موفق', 'Restore complete');
  String get restoreSuccessBody => _t(
    'اطلاعات از فایل پشتیبان بازیابی شد.',
    'Your data was restored from the backup.',
  );
  String get invalidBackup => _t(
    'این فایل، پشتیبان معتبر CampusLife نیست.',
    "This file isn't a valid CampusLife backup.",
  );
  String get fileAccessFailed =>
      _t('دسترسی به فایل ممکن نشد.', "Couldn't access the file.");

  // Schema v4: extension history (§9.2), exam title/description (§3.4.3)
  String get examTitleLabel => _t('عنوان', 'Title');
  String get examTitleHint => _t('مثلاً کوییز ۲', 'e.g. Quiz 2');

  /// An exam's name: its own title, else its type ("Midterm").
  String examLabel(String type, String? title) => title ?? examType(type);
  String extensionHistory(int n) =>
      _t('تاریخچه تمدید ($n)', 'Extension history ($n)');
  String get extensionHistoryTitle =>
      _t('تاریخچه تمدید مهلت', 'Deadline extension history');
  String extensionFromTo(String from, String to) =>
      _t('از $from به $to', '$from → $to');
  String extensionNumber(int n) => _t('تمدید $n', 'Extension $n');
  String recordedOn(String date) => _t('ثبت: $date', 'Recorded $date');
  String get noReasonGiven => _t('بدون توضیح', 'No reason given');

  // Quick add (Product Overview §3.1) and week start (§7)
  String get quickAdd => _t('ثبت سریع', 'Quick add');
  String get whichCourse => _t('برای کدام درس؟', 'Which course?');
  String get weekStartTitle => _t('روز آغاز هفته', 'First day of the week');

  // App lock (SCR_Sup_06)
  String get lockTitle => _t('ورود به کمپس‌لایف', 'Unlock CampusLife');
  String get enterPin =>
      _t('پین ۴ رقمی را وارد کنید', 'Enter your 4-digit PIN');
  String get wrongPin => _t('پین اشتباه است', 'Wrong PIN');
  String tooManyAttempts(int seconds) => _t(
    'تلاش‌های ناموفق زیاد؛ $seconds ثانیه صبر کنید',
    'Too many attempts. Try again in $seconds s',
  );
  String get fingerprintUnlock =>
      _t('ورود با اثر انگشت', 'Unlock with fingerprint');
  String get biometricReason => _t(
    'برای ورود به کمپس‌لایف، اثر انگشت خود را تأیید کنید',
    'Confirm your fingerprint to open CampusLife',
  );
  String get setPinTitle => _t('تعیین پین', 'Set a PIN');
  String get choosePin =>
      _t('یک پین ۴ رقمی انتخاب کنید', 'Choose a 4-digit PIN');
  String get confirmPin => _t('پین را دوباره وارد کنید', 'Enter the PIN again');
  String get pinMismatch => _t(
    'پین‌ها یکسان نبودند؛ دوباره انتخاب کنید',
    "The PINs didn't match. Choose again",
  );
  String get currentPinTitle => _t('تأیید هویت', 'Confirm it\'s you');
  String get enterCurrentPin =>
      _t('پین فعلی را وارد کنید', 'Enter your current PIN');
  String get securityTitle => _t('امنیت و ورود', 'Security & sign-in');
  String get pinLock => _t('ورود با پین', 'PIN lock');
  String get pinLockHint => _t(
    'هنگام باز کردن برنامه پین خواسته می‌شود',
    'Ask for a PIN when the app opens',
  );
  String get biometricLock => _t('ورود با اثر انگشت', 'Fingerprint unlock');
  String get biometricNeedsPin =>
      _t('ابتدا ورود با پین را فعال کنید', 'Turn on the PIN lock first');
  String get biometricUnavailable => _t(
    'اثر انگشتی روی این گوشی ثبت نشده است',
    'No fingerprint is set up on this phone',
  );
  String get biometricHint =>
      _t('پین همچنان به‌عنوان جایگزین کار می‌کند', 'Your PIN still works too');
  String get changePin => _t('تغییر پین', 'Change PIN');
  String get lockOn => _t('قفل برنامه فعال شد', 'App lock is on');
  String get lockOff => _t('قفل برنامه غیرفعال شد', 'App lock is off');
  String get pinChanged => _t('پین تغییر کرد', 'PIN changed');
  String get deleteDigit => _t('پاک کردن', 'Delete');

  // Semester management
  String get semesters => _t('مدیریت نیم‌سال‌ها', 'Semesters');
  String get semestersSubtitle => _t('آرشیو و ترم جدید', 'Archive & new term');
  String get currentSemester => _t('ترم جاری', 'Current');
  String coursesCredits(int courses, int credits) =>
      _t('$courses درس • $credits واحد', '$courses courses • $credits credits');
  String get endSemester => _t('اتمام نیم‌سال', 'End semester');
  String get endSemesterTitle =>
      _t('اتمام نیم‌سال جاری؟', 'End the current semester?');
  String get endSemesterBody => _t(
    'دروس و نمرات این ترم در حافظه دستگاه آرشیو شده و ترم جدید آغاز می‌شود. فعالیت‌های ناتمام در آرشیو همین ترم می‌مانند.',
    'This term\'s courses and grades are archived on this device and a new term begins. Unfinished work stays in the archive.',
  );
  String get archiveAndStart => _t('آرشیو و شروع', 'Archive & start');
  String get finalGpa => _t('معدل نهایی (اختیاری)', 'Final GPA (optional)');
  String get gpaRange => _t(
    'معدل باید عددی بین ۰ تا ۲۰ باشد',
    'GPA must be a number from 0 to 20',
  );
  String get previousSemesters => _t('ترم‌های پیشین', 'Previous semesters');
  String get noArchivedSemesters =>
      _t('هنوز ترمی آرشیو نشده است', 'No archived semesters yet');
  String get newSemester => _t('ایجاد نیم‌سال جدید', 'Create new semester');
  String get noActiveSemester =>
      _t('نیم‌سال فعالی وجود ندارد', 'No active semester');
  String get editSemester => _t('ویرایش نیم‌سال', 'Edit semester');
  String get deleteSemester => _t('حذف نیم‌سال', 'Delete semester');
  String get archived => _t('آرشیو شده', 'Archived');
  String get gpaNotSet => _t('معدل ثبت نشده', 'No GPA');
  String get gpaLabel => _t('معدل (اختیاری)', 'GPA (optional)');
  String deleteSemesterConfirm(String title) => _t(
    '«$title» و همه دروس و فعالیت‌هایش حذف شود؟ این کار قابل بازگشت نیست.',
    'Delete "$title" with all its courses and activities? This cannot be undone.',
  );
  String get endMustBeAfterStart => _t(
    'تاریخ پایان باید بعد از تاریخ شروع باشد',
    'End date must be after the start date',
  );

  // Notifications — texts of the notifications themselves
  String get todayAt => _t('امروز ساعت', 'today at');
  String get tomorrowAt => _t('فردا ساعت', 'tomorrow at');
  String reminderDue(String when) => _t('مهلت تحویل $when', 'Due $when');
  String reminderPhaseDue(String when) =>
      _t('مهلت فاز پروژه $when', 'Project phase due $when');
  String reminderExam(String type) =>
      _t('یادآور آزمون $type', '$type reminder');
  String reminderExamWhen(String when) => _t('آزمون $when', 'Exam $when');
  String get reminderClass =>
      _t('کلاس در ۱۵ دقیقه آینده', 'Class in 15 minutes');
  String reminderEventStarts(String when) => _t('شروع $when', 'Starts $when');
  String get testNotificationTitle =>
      _t('اعلان آزمایشی CampusLife', 'CampusLife test notification');
  String get testNotificationBody =>
      _t('اعلان‌ها به درستی کار می‌کنند.', 'Notifications are working.');
  String get channelName => _t('یادآورها', 'Reminders');
  String get channelDescription => _t(
    'یادآور مهلت‌ها، آزمون‌ها، کلاس‌ها و رویدادها',
    'Deadlines, exams, classes and events',
  );

  // Notifications — screen and settings
  String get notificationsTitle =>
      _t('یادآورها و اعلان‌ها', 'Reminders & notifications');
  String get notificationsSubtitle =>
      _t('اعلان‌های محلی', 'Local notifications');
  String get upcomingReminders => _t('یادآورهای پیش‌رو', 'Upcoming');
  String get recentNotifications => _t('اعلان‌های اخیر', 'Recent');
  String get noReminders => _t(
    'یادآوری برای روزهای آینده برنامه‌ریزی نشده است',
    'No reminders scheduled for the coming days',
  );
  String get notificationSettings =>
      _t('تنظیمات اعلان‌ها', 'Notification settings');
  String get notificationsEnabled => _t('فعال‌سازی یادآورها', 'Reminders');
  String get remindAssignments => _t('مهلت تمرین‌ها', 'Assignment deadlines');
  String get remindPhases => _t('مهلت فازهای پروژه', 'Project phases');
  String get remindExams => _t(
    'آزمون‌ها (۳ روز، ۱ روز و صبح روز آزمون)',
    'Exams (3 days, 1 day and that morning)',
  );
  String get remindEvents => _t(
    'رویدادهای دارای یادآور (۱ ساعت قبل)',
    'Events with a reminder (1 hour before)',
  );
  String get remindClasses =>
      _t('کلاس‌ها (۱۵ دقیقه قبل)', 'Classes (15 minutes before)');
  String get defaultReminderTime =>
      _t('زمان پیش‌فرض یادآوری مهلت‌ها', 'Default deadline reminder');
  String beforeLead(int minutes) => switch (minutes) {
    60 => _t('۱ ساعت قبل', '1 hour before'),
    180 => _t('۳ ساعت قبل', '3 hours before'),
    1440 => _t('۱ روز قبل', '1 day before'),
    2880 => _t('۲ روز قبل', '2 days before'),
    _ => _t('$minutes دقیقه قبل', '$minutes min before'),
  };
  String get sendTestNotification =>
      _t('ارسال اعلان آزمایشی', 'Send a test notification');
  String get permissionDenied => _t(
    'اجازه نمایش اعلان داده نشده است',
    'Notifications are not allowed for this app',
  );
  String get allow => _t('اجازه دادن', 'Allow');
  String get exactAlarms => _t('زمان‌بندی دقیق', 'Exact timing');
  String get exactAlarmsHint => _t(
    'بدون این مجوز، اندروید ممکن است یادآورها را چند دقیقه دیرتر نمایش دهد.',
    'Without it, Android may deliver reminders a few minutes late.',
  );
  String get exactAlarmsOn => _t('فعال', 'On');
  String get batteryTip => _t(
    'اگر یادآورها دیر می‌رسند، بهینه‌سازی باتری را برای CampusLife خاموش کنید.',
    'If reminders arrive late, turn off battery optimization for CampusLife.',
  );
  String inMinutes(int n) => _t('$n دقیقه دیگر', 'in $n min');
  String inHours(int n) => _t('$n ساعت دیگر', 'in $n h');
  String daysLeftShort(int n) => _t('$n روز مانده', '$n days left');
  String minutesAgo(int n) => _t('$n دقیقه پیش', '$n min ago');
  String hoursAgo(int n) => _t('$n ساعت پیش', '$n h ago');
  String get yesterday => _t('دیروز', 'Yesterday');
  String daysAgo(int n) => _t('$n روز پیش', '$n days ago');
  String get justNow => _t('همین حالا', 'Just now');

  // Splash & onboarding
  String get loading => _t('در حال بارگذاری...', 'Loading…');
  String get appNameLocal => _t('کمپس‌لایف', 'CampusLife');
  String get onboardingTagline =>
      _t('مدیریت آفلاین زندگی دانشگاهی', 'Your university life, offline');
  String get onboardingBody => _t(
    'کلاس‌ها، تکالیف، پروژه‌ها و امتحانات خود را بدون نیاز به اینترنت مدیریت کنید.',
    'Manage your classes, assignments, projects and exams — no internet needed.',
  );
  String get start => _t('شروع', 'Get started');
  String get skipSetup => _t('ورود بدون تنظیمات', 'Skip setup');
  String get languageAndTheme => _t('زبان و پوسته', 'Language & theme');
  String get languageAndThemeHint => _t(
    'زبان و ظاهر برنامه را انتخاب کنید.',
    'Choose the app\'s language and look.',
  );
  String get appThemeLabel => _t('پوسته برنامه:', 'Theme:');
  String get startUsing => _t('شروع استفاده', 'Start using');

  // Global search
  String get searchTitle => _t('جستجوی سراسری', 'Search');
  String get searchSubtitle =>
      _t('دروس، تمارین و آزمون‌ها', 'Courses, assignments and exams');
  String get searchHint => _t('جستجو...', 'Search…');
  String get searchEmptyHint => _t(
    'در دروس، تمرین‌ها، پروژه‌ها، آزمون‌ها، کلاس‌ها و رویدادها جستجو کنید',
    'Search courses, assignments, projects, exams, classes and events',
  );
  String get noResults => _t('نتیجه‌ای یافت نشد', 'No results');
  String get all => _t('همه', 'All');
  String get kindCourse => _t('درس', 'Course');
  String get kindProject => _t('پروژه', 'Project');
  String get classesPlural => _t('کلاس‌ها', 'Classes');

  String status(AssignmentStatus s) => switch (s) {
    AssignmentStatus.notStarted => _t('شروع‌نشده', 'Not started'),
    AssignmentStatus.inProgress => _t('در حال انجام', 'In progress'),
    AssignmentStatus.extended => _t('تمدیدشده', 'Extended'),
    AssignmentStatus.overdue => _t('دیرکرده', 'Overdue'),
    AssignmentStatus.completed => _t('تکمیل‌شده', 'Completed'),
  };

  String examType(String type) => switch (type) {
    'midterm' => _t('میان‌ترم', 'Midterm'),
    'final' => _t('پایان‌ترم', 'Final'),
    'quiz' => _t('کوییز', 'Quiz'),
    _ => type,
  };
}
