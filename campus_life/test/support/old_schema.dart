import 'package:campus_life/data/database.dart';

/// Turns a freshly created (current-schema) database back into a v4 one,
/// like the copy already installed on a phone before schema v5.
Future<void> downgradeToV4(AppDatabase db) async {
  await db.customStatement('DROP TABLE event_posters');
  await db.customStatement('ALTER TABLE events DROP COLUMN description');
  await db.customStatement('PRAGMA user_version = 4');
}

/// The same, back to v3 (before schema v4).
Future<void> downgradeToV3(AppDatabase db) async {
  await downgradeToV4(db);
  await db.customStatement('DROP TABLE deadline_extensions');
  await db.customStatement('ALTER TABLE exams DROP COLUMN title');
  await db.customStatement('ALTER TABLE exams DROP COLUMN description');
  await db.customStatement(
    'ALTER TABLE project_phases DROP COLUMN description',
  );
  await db.customStatement('PRAGMA user_version = 3');
}
