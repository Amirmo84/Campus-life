<div align="center">

<img src="CampusLife_Logo.png" alt="CampusLife logo" width="120" />

# CampusLife

**An offline-first academic planner for university students**
همراه مدیریت زندگی تحصیلی دانشجو

![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.13-0175C2?logo=dart&logoColor=white)
![Platforms](https://img.shields.io/badge/platforms-Android%20%7C%20iOS-3DDC84)
![Tests](https://img.shields.io/badge/tests-207%20passing-16A34A)
![Offline](https://img.shields.io/badge/data-100%25%20on--device-7C3AED)

</div>

CampusLife keeps a whole semester in one place: weekly classes, courses,
assignments with question checklists, multi-phase projects, exams and campus
events — on a calendar that speaks **Jalali (Shamsi)** and **Persian (RTL)** first.

There is **no backend, no account and no tracking**. Everything lives in a
SQLite database on the phone.

---

## Screenshots

| Dashboard | Course details | Weekly timetable |
|:---:|:---:|:---:|
| <img src="docs/screenshots/dashboard.png" width="250" /> | <img src="docs/screenshots/course_details.png" width="250" /> | <img src="docs/screenshots/timetable.png" width="250" /> |
| **Academic calendar** | **Reminders** | **Dark mode** |
| <img src="docs/screenshots/calendar.png" width="250" /> | <img src="docs/screenshots/notifications.png" width="250" /> | <img src="docs/screenshots/dashboard_dark.png" width="250" /> |
| **Search** | **Jalali date picker** | **App lock** |
| <img src="docs/screenshots/search.png" width="250" /> | <img src="docs/screenshots/date_picker.png" width="250" /> | <img src="docs/screenshots/lock.png" width="250" /> |
| **English (LTR)** | **Splash** | **Onboarding** |
| <img src="docs/screenshots/dashboard_en.png" width="250" /> | <img src="docs/screenshots/splash.png" width="250" /> | <img src="docs/screenshots/onboarding_2.png" width="250" /> |

<sub>Rendered from the real app with sample data by
[`campus_life/tool/screenshots_test.dart`](campus_life/tool/screenshots_test.dart).</sub>

---

## Features

**🏠 Dashboard** — today's date (Jalali) and semester, GPA / credits / active
tasks, today's classes, the most urgent deadlines with live status, and upcoming
exams with a countdown. Every card opens the matching course tab.

**📚 Courses & course details** — each course has four tabs:
- **Overview** — instructor, credits, room, weekly sessions, activity summary
- **Assignments** — question checklist with progress, complete / reopen, and
  **deadline extensions** that keep the original deadline on record
- **Projects** — project → phases → tasks, with the current phase highlighted
- **Exams** — quiz / midterm / final, seat, topics, and a preparation slider

**🗓 Weekly timetable** — Saturday → Friday with dates, a red *now* line, an
*in progress* badge, a class added on several days at once (same time), and
**clash detection** (live warning while editing, badges
on clashing classes).

**📅 Academic calendar** — Jalali month and week views, colored dots per activity
type, filters by type and course, and a day agenda that merges classes, deadlines,
project phases, exams and events.

**🎉 Events** — seminars, workshops, cultural and personal events with category,
location, organizer and a reminder flag.

**👤 Profile** — name, student number, major and faculty; the dashboard greets you
by name.

**🚀 Splash & onboarding** — a native launch splash hands over to the designed
splash (in your saved theme and language) while the app starts; first launch
shows a two-step welcome with language and theme cards that apply live.

**🔎 Search** — one box over courses, assignments, projects, exams, classes and
events, with filter chips; forgiving of how Persian is typed (half-spaces, Arabic
ي/ك, Persian or Latin digits, any word order).

**🔔 Reminders** — local notifications, no server: assignment deadlines (at your
default lead time and 1 hour before), project phases, exams (3 days, 1 day and
that morning), events with a reminder, and optionally every class 15 minutes
before. Edit a deadline and its reminders move; complete an item and they're
cancelled. A *Reminders & notifications* screen shows what's coming and what was
recently delivered; tapping a notification opens the right course tab.

**🎓 Semesters** — end the term with a confirmation (and an optional final GPA,
typed in Persian or English digits); it's archived with all its courses and work,
and a fresh term begins. Past terms stay browsable, with GPA and credits.

**🌐 Persian & English** — Persian (right-to-left, Jalali dates, Persian digits) is
the default; English (left-to-right, Gregorian) is one tap away. **Light and dark
themes** follow the design file's tokens. Theme and language are remembered and
applied before the first frame.

### Assignment status — computed, never stored

| Status | Rule |
|---|---|
| ✅ Completed | marked as done (a completed item is **never** overdue) |
| 🔴 Overdue | not done and past the effective deadline (extended, if any) |
| 🟠 Extended | not done, has an extension that hasn't passed yet |
| 🔵 In progress | not done, at least one checklist item ticked |
| ⚪ Not started | none of the above |

---

## Tech stack

| | |
|---|---|
| UI | Flutter · Material 3 |
| State | [Riverpod 3](https://riverpod.dev) |
| Database | [Drift](https://drift.simonbinder.eu) on SQLite (reactive `watch()` queries) |
| Calendar | [`shamsi_date`](https://pub.dev/packages/shamsi_date) — Jalali ↔ Gregorian |
| Notifications | [`flutter_local_notifications`](https://pub.dev/packages/flutter_local_notifications) + `timezone` / `flutter_timezone` |
| i18n | `intl` + `flutter_localizations` |
| Font | [Vazirmatn](https://github.com/rastikerdar/vazirmatn) (SIL OFL 1.1), bundled |

---

## Repository layout

```
.
├── campus_life/                       # The Flutter app
│   ├── lib/
│   │   ├── core/                      #   theme tokens, strings (fa/en), date utils
│   │   ├── domain/                    #   pure rules: status, clashes, agenda
│   │   ├── data/                      #   Drift tables + all queries
│   │   └── ui/                        #   screens and widgets
│   ├── test/                          #   207 unit, database and widget tests
│   ├── tool/screenshots_test.dart     #   regenerates docs/screenshots
│   └── README.md                      #   ← detailed code walkthrough
├── docs/screenshots/                  # Images used above
├── Campuslife Product Overview.pdf    # Product spec (Persian)
├── CampusLife_inspect.figcraft        # UI design: tokens, components, all screens
├── DATABASE_SCHEMA.md                 # SQLite schema and JSON export format
├── CampusLife_Logo.png
└── LICENSE.txt                        # CC BY-NC 4.0 (design & spec materials)
```

📖 **For the architecture, every file, and the business rules, see the
[code walkthrough in `campus_life/README.md`](campus_life/README.md).**

---

## Getting started

**Requirements:** Flutter 3.47+ (Dart 3.13+), and an Android device/emulator or
Xcode for iOS.

```bash
git clone <this-repo-url>
cd <repo>/campus_life

flutter pub get
dart run build_runner build   # generates lib/data/database.g.dart (after schema changes)
flutter run
```

> `lib/data/database.g.dart` is committed, so a fresh clone runs without the
> code-generation step. Re-run `build_runner` whenever `lib/data/tables.dart` or
> `database.dart` changes.

### Tests

```bash
cd campus_life
flutter analyze
flutter test --timeout 30s
```

| Suite | Covers |
|---|---|
| `assignment_status_test` | every status rule, Jalali dates, Persian digits |
| `database_test` | semesters, credits, checklist progress, extensions, cascades, projects |
| `timetable_test` | clash rules, timetable screen, add/edit/delete sessions, day switching |
| `calendar_test` | Jalali/Gregorian month grids, agenda building and filters, calendar screen |
| `course_details_test` | every Course Details tab in Persian and English |
| `form_layout_test` | every form sheet fits 411dp and 360dp phones, in both languages |
| `profile_test` | v1 → v2 database upgrade, saved settings, profile screen |
| `semesters_test` | GPA input (Persian digits), archive rules, end-of-term flow, archived semesters |
| `onboarding_test` | onboarding flows (live language/theme, skip, returning users), layouts, splash |
| `search_test` | Persian-aware matching and ranking, filter chips, opening results |
| `date_picker_test` | Jalali/Gregorian months, ranges, cancel, semester form |
| `notifications_test` | reminder planning rules, rescheduling on edit/complete, exact-timing fallback, v2 → v3 upgrade, screens |

### Regenerating the screenshots

```bash
cd campus_life
flutter test tool/screenshots_test.dart   # writes ../docs/screenshots/*.png
```

(It loads the app's bundled Vazirmatn font, so screenshots match the device.)

---

## Building on restricted networks

Developed on a network where `pub.dev` and Google's Maven/SDK servers are
unreachable. If you hit the same:

| Problem | Fix |
|---|---|
| `flutter pub get` → 403 | `export PUB_HOSTED_URL=https://pub.flutter-io.cn` |
| Gradle: *Could not find com.android.tools.build:gradle* | already handled — the Android build lists the Aliyun Maven mirrors first, with Google/Maven Central as fallbacks |
| Gradle: *CMake '3.22.1' was not found* | install CMake (e.g. `brew install cmake ninja`) and add `local.cmakeVersion=<your version>` to `~/.gradle/gradle.properties` — the build applies it to plugins that compile native code |

On an unrestricted network none of this is needed.

---

## Roadmap

- [x] Dashboard, courses, course details (assignments, projects, exams)
- [x] Weekly timetable with clash detection
- [x] Academic calendar (month / week) and events
- [x] Persian (RTL, Jalali) and English, light and dark themes
- [x] Profile, and remembering theme / language across restarts
- [x] Semester management — archive, history, end-of-term flow
- [x] Local notifications and reminders
- [x] Splash and onboarding
- [x] Data management: JSON backup and restore (format in [`DATABASE_SCHEMA.md`](DATABASE_SCHEMA.md) §3)
- [x] Bundled font: Vazirmatn (Persian + Latin)
- [x] Jalali date picker (Gregorian in English), shared by every form
- [x] Global search
- [x] Lock screen (PIN / fingerprint)
- [x] Quick add from the dashboard (assignment, exam, project, class, event, course)
- [x] First day of the week setting (Saturday / Sunday / Monday)
- [x] Deadline extension history; exam title and description; phase descriptions (schema v4)
- [x] Event description and poster (schema v5)
- [x] Profile photo

---

## License

The product specification, design file and logo are licensed under
**[CC BY-NC 4.0](LICENSE.txt)**.
