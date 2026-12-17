import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:saakhbahi/core/database/migrations/migration_manager.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('saakhbahi_mig_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('creates pre-migration backup and retains at most 5 historical copies', () async {
    final fakeDb = File(p.join(tempDir.path, 'saakhbahi_encrypted.db'));
    await fakeDb.writeAsString('ENCRYPTED_DB_HEADER_V1');

    final backupDir = Directory(p.join(tempDir.path, 'pre_migration_backups'));
    for (int i = 0; i < 7; i++) {
      await MigrationManager.createPreMigrationBackup(
        databaseFile: fakeDb,
        backupDir: backupDir,
        fromVersion: 1,
        toVersion: 2,
      );
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }

    final copies = backupDir.listSync().whereType<File>().toList();
    expect(copies.length, 5);
  });
}
