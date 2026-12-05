import 'package:campus_life/data/database.dart';

/// Turns a freshly created (current-schema) database back into a v3 one,
/// like the copy already installed on a phone before schema v4.
Future<void> downgradeToV3(AppDatabase db) async {
  await db.customStatement('DROP TABLE deadline_extensions');
  await db.customStatement('ALTER TABLE exams DROP COLUMN title');
  await db.customStatement('ALTER TABLE exams DROP COLUMN description');
  await db.customStatement(
    'ALTER TABLE project_phases DROP COLUMN description',
  );
  await db.customStatement('PRAGMA user_version = 3');
}
