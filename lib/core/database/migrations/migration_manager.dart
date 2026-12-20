import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../schema_sql.dart';

/// Handles safe, non-destructive database upgrades and pre-migration backups.
/// Destructive migration is strictly prohibited across all versions of SaakhBahi.
class MigrationManager {
  /// v1: initial schema.
  /// v2: loans.closed_at, peers.revoked_at, indexes, integrity triggers,
  ///     legacy-data repair (active loans under recycled persons).
  static const int currentSchemaVersion = 2;
  static const int maxPreMigrationBackups = 5;
  static const String preMigrationPrefix = 'pre_migration_';

  // ---------------------------------------------------------------------------
  // Backups
  // ---------------------------------------------------------------------------

  /// Synchronous copy so it can run inside NativeDatabase's `setup` callback
  /// (background isolate) *before* drift starts migrating.
  /// The caller should run `PRAGMA wal_checkpoint(TRUNCATE)` first.
  static File? createPreMigrationBackupSync({
    required File databaseFile,
    required Directory backupDir,
    required int fromVersion,
    required int toVersion,
  }) {
    if (!databaseFile.existsSync()) return null;
    backupDir.createSync(recursive: true);

    final ts = DateTime.now().millisecondsSinceEpoch;
    final backupPath = p.join(
      backupDir.path,
      '${preMigrationPrefix}v${fromVersion}_to_v${toVersion}_$ts.db',
    );
    final copied = databaseFile.copySync(backupPath);
    pruneBackupsSync(
      dir: backupDir,
      prefix: preMigrationPrefix,
      keep: maxPreMigrationBackups,
    );
    return copied;
  }

  /// Copies the encrypted SQLite database file into [backupDir] before any
  /// schema migration executes, keeping the latest [maxPreMigrationBackups] copies.
  static Future<File?> createPreMigrationBackup({
    required File databaseFile,
    required Directory backupDir,
    required int fromVersion,
    required int toVersion,
  }) async {
    return createPreMigrationBackupSync(
      databaseFile: databaseFile,
      backupDir: backupDir,
      fromVersion: fromVersion,
      toVersion: toVersion,
    );
  }

  /// Keeps only the newest [keep] files in [dir] whose name starts with
  /// [prefix] and ends with `.db` (newest = last modified, name as tie-break).
  static void pruneBackupsSync({
    required Directory dir,
    required String prefix,
    required int keep,
  }) {
    if (!dir.existsSync()) return;
    final effectiveKeep = keep < 1 ? 1 : keep;
    final files = dir.listSync().whereType<File>().where((f) {
      final name = p.basename(f.path);
      return name.startsWith(prefix) && name.endsWith('.db');
    }).toList();

    files.sort((a, b) {
      final byTime = b.lastModifiedSync().compareTo(a.lastModifiedSync());
      if (byTime != 0) return byTime;
      return p.basename(b.path).compareTo(p.basename(a.path));
    });

    for (final old in files.skip(effectiveKeep)) {
      try {
        old.deleteSync();
      } on FileSystemException {
        // Best effort: a locked old backup must never block the app.
      }
    }
  }

  static Future<void> pruneBackups({
    required Directory dir,
    required String prefix,
    required int keep,
  }) async {
    pruneBackupsSync(dir: dir, prefix: prefix, keep: keep);
  }

  // ---------------------------------------------------------------------------
  // Schema extras (indexes + triggers) — same statements for create & upgrade
  // ---------------------------------------------------------------------------

  static Future<void> installSchemaExtras(GeneratedDatabase database) async {
    for (final statement in SchemaSql.all) {
      await database.customStatement(statement);
    }
  }

  // ---------------------------------------------------------------------------
  // Step migrations
  // ---------------------------------------------------------------------------

  /// Executes ordered, step-by-step non-destructive schema upgrades from [from] to [to].
  /// Future versions add explicit `if (from < 3) { ... }` steps below.
  static Future<void> runStepMigrations({
    required Migrator migrator,
    required GeneratedDatabase database,
    required int from,
    required int to,
  }) async {
    if (from > to) {
      throw StateError(
        'Refusing downgrade from schema v$from to v$to to protect user data.',
      );
    }

    if (from < 2) {
      await _migrateToV2(database);
    }

    // Always (re)install indexes/triggers; every statement is idempotent.
    await installSchemaExtras(database);
  }

  static Future<void> _migrateToV2(GeneratedDatabase db) async {
    await _addColumnIfMissing(
      db,
      table: 'loans',
      column: 'closed_at',
      definition: 'INTEGER',
    );
    await _addColumnIfMissing(
      db,
      table: 'peers',
      column: 'revoked_at',
      definition: 'INTEGER',
    );

    // Back-fill closed_at for loans that were already settled.
    await db.customStatement(
      "UPDATE loans SET closed_at = updated_at WHERE status = 'paid' AND closed_at IS NULL",
    );

    // Repair legacy data: v1 did not cascade person deletion to loans, so a
    // loan could stay "active" under a person who sits in the recycle bin.
    // Move such loans to the recycle bin too (fully restorable).
    await db.customStatement('''
UPDATE loans
SET is_deleted = 1,
    deleted_at = COALESCE((SELECT pr.deleted_at FROM persons pr WHERE pr.id = loans.person_id),
                          (SELECT pr.updated_at FROM persons pr WHERE pr.id = loans.person_id)),
    updated_at = COALESCE((SELECT pr.deleted_at FROM persons pr WHERE pr.id = loans.person_id),
                          (SELECT pr.updated_at FROM persons pr WHERE pr.id = loans.person_id))
WHERE is_deleted = 0
  AND person_id IN (SELECT id FROM persons WHERE is_deleted = 1)''');
  }

  static Future<void> _addColumnIfMissing(
    GeneratedDatabase db, {
    required String table,
    required String column,
    required String definition,
  }) async {
    final info = await db.customSelect('PRAGMA table_info($table)').get();
    final exists = info.any((row) => row.read<String>('name') == column);
    if (!exists) {
      await db.customStatement(
        'ALTER TABLE $table ADD COLUMN $column $definition',
      );
    }
  }
}
