import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

/// Handles safe, non-destructive database upgrades and pre-migration backups.
/// Destructive migration is strictly prohibited across all versions of SaakhBahi.
class MigrationManager {
  static const int currentSchemaVersion = 1;
  static const int maxPreMigrationBackups = 5;

  /// Copies the encrypted SQLite database file into [backupDir] before any
  /// schema migration executes, keeping the latest [maxPreMigrationBackups] copies.
  static Future<File?> createPreMigrationBackup({
    required File databaseFile,
    required Directory backupDir,
    required int fromVersion,
    required int toVersion,
  }) async {
    if (!await databaseFile.exists()) return null;
    await backupDir.create(recursive: true);

    final ts = DateTime.now().millisecondsSinceEpoch;
    final backupPath = p.join(
      backupDir.path,
      'pre_migration_v${fromVersion}_to_v${toVersion}_$ts.db',
    );
    final copied = await databaseFile.copy(backupPath);

    // Prune older pre-migration copies beyond retention cap
    final copies = backupDir
        .listSync()
        .whereType<File>()
        .where((f) => p.basename(f.path).startsWith('pre_migration_'))
        .toList()
      ..sort((a, b) => p.basename(b.path).compareTo(p.basename(a.path)));

    if (copies.length > maxPreMigrationBackups) {
      for (final old in copies.sublist(maxPreMigrationBackups)) {
        await old.delete();
      }
    }
    return copied;
  }

  /// Executes ordered, step-by-step non-destructive schema upgrades from [from] to [to].
  static Future<void> runStepMigrations({
    required Migrator migrator,
    required int from,
    required int to,
  }) async {
    if (from > to) {
      throw StateError(
        'Refusing downgrade from schema v$from to v$to to protect user data.',
      );
    }
    // v1 is the initial production schema. Future versions add explicit
    // `if (from < 2) { ... }` non-destructive steps here.
  }
}
