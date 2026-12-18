import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:saakhbahi/core/database/app_database.dart';
import 'package:saakhbahi/core/security/crypto_service.dart';
import 'package:saakhbahi/core/security/key_manager.dart';
import 'package:saakhbahi/core/security/secure_kv_store.dart';
import 'package:saakhbahi/services/backup/encrypted_backup_service.dart';
import 'package:saakhbahi/services/contacts/contact_sync_service.dart';
import 'package:saakhbahi/services/contacts/encrypted_contacts_vault.dart';

class _MemStore implements SecureKvStore {
  final Map<String, String> _m = {};
  @override
  Future<void> delete(String key) async => _m.remove(key);
  @override
  Future<String?> read(String key) async => _m[key];
  @override
  Future<void> write(String key, String value) async => _m[key] = value;
}

void main() {
  test('unlinked phone contacts stay encrypted locally and NEVER enter .sbak backups', () async {
    final tmpDir = await Directory.systemTemp.createTemp('saakhbahi_contacts_iso_');
    addTearDown(() => tmpDir.delete(recursive: true));

    final km = KeyManager(store: _MemStore(), pinParams: Argon2Params.fastTest);
    final vault = EncryptedContactsVault(
      keyManager: km,
      dirProvider: () async => tmpDir,
    );
    final syncSvc = ContactSyncService(vault: vault);

    const activeContact = CachedPhoneContact(
      deviceContactId: 'c1',
      displayName: 'Vikram Ledger',
      primaryPhone: '9876500001',
    );
    const privateUnlinkedContact = CachedPhoneContact(
      deviceContactId: 'c2',
      displayName: 'Private Friend Never Backup',
      primaryPhone: '9876500002',
    );

    await vault.saveContacts([activeContact, privateUnlinkedContact]);

    // 1. Disk cache must be encrypted
    final rawCache =
        await File(p.join(tmpDir.path, 'contacts_cache_never_backup.sbc')).readAsBytes();
    expect(
      utf8.decode(rawCache, allowMalformed: true),
      isNot(contains('Private Friend Never Backup')),
    );

    // 2. Promote ONLY activeContact into AppDatabase
    final srcDb = AppDatabase.forTesting();
    final dstDb = AppDatabase.forTesting();
    addTearDown(() async {
      await srcDb.close();
      await dstDb.close();
    });
    await syncSvc.promoteContactToLedgerPerson(db: srcDb, contact: activeContact);

    // 3. Create .sbak backup and restore into fresh DB
    final backupSvc = EncryptedBackupService(kdfParams: Argon2Params.fastTest);
    final sbakFile = File(p.join(tmpDir.path, 'iso_check.sbak'));
    await backupSvc.createEncryptedBackup(
      db: srcDb,
      password: 'BackupPass#2026',
      outputFile: sbakFile,
    );
    await backupSvc.restoreFromBackup(
      db: dstDb,
      backupFile: sbakFile,
      password: 'BackupPass#2026',
    );

    final restoredPersons = await dstDb.select(dstDb.persons).get();
    expect(restoredPersons.length, 1);
    expect(restoredPersons.single.name, 'Vikram Ledger');
    expect(
      restoredPersons.any((p) => p.name == 'Private Friend Never Backup'),
      isFalse,
    );
  });
}
