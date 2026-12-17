import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:saakhbahi/core/database/app_database.dart';
import 'package:saakhbahi/core/money/loan_ledger_engine.dart';
import 'package:saakhbahi/core/money/money.dart';
import 'package:saakhbahi/core/security/crypto_service.dart';
import 'package:saakhbahi/services/backup/encrypted_backup_service.dart';

void main() {
  late Directory tempDir;
  late EncryptedBackupService service;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('saakhbahi_backup_test_');
    service = EncryptedBackupService(kdfParams: Argon2Params.fastTest);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('encrypts full DB with Argon2id+AES-256-GCM and restores cleanly into a fresh DB', () async {
    final sourceDb = AppDatabase.forTesting();
    final targetDb = AppDatabase.forTesting();
    addTearDown(() async {
      await sourceDb.close();
      await targetDb.close();
    });

    final personId = await sourceDb.createPerson(
      PersonsCompanion.insert(name: 'महेश वर्मा', phone: const Value('9123456789')),
    );
    final loanId = await sourceDb.createLoan(
      LoansCompanion.insert(
        personId: personId,
        direction: 'given',
        principalPaise: 1000000,
        transactionDate: DateTime(2026, 1, 1),
        reason: const Value('खाद और बीज'),
        interestMode: const Value('rupees_per_100_per_month'),
        interestRateBps: const Value(200),
      ),
    );
    await sourceDb.recordPayment(
      loanId: loanId,
      amount: Money.fromRupees(2000),
      paymentDate: DateTime(2026, 2, 1),
      allocationMode: PaymentAllocationMode.interestFirst,
    );

    final backupFile = File(p.join(tempDir.path, 'test_backup.sbak'));
    await service.createEncryptedBackup(
      db: sourceDb,
      password: 'StrongPassword#2026',
      outputFile: backupFile,
    );

    // Ensure raw backup bytes contain NO plaintext personal data
    final rawDisk = await backupFile.readAsBytes();
    final rawText = utf8.decode(rawDisk, allowMalformed: true);
    expect(rawText, isNot(contains('महेश वर्मा')));
    expect(rawText, isNot(contains('9123456789')));

    // Wrong password must fail cleanly
    await expectLater(
      () => service.restoreFromBackup(
        db: targetDb,
        backupFile: backupFile,
        password: 'WrongPassword#999',
      ),
      throwsA(isA<BackupWrongPasswordException>()),
    );

    // Correct password restores all tables accurately
    final info = await service.restoreFromBackup(
      db: targetDb,
      backupFile: backupFile,
      password: 'StrongPassword#2026',
    );
    expect(info.recordCount, 3); // 1 person + 1 loan + 1 payment

    final restoredPersons = await targetDb.select(targetDb.persons).get();
    final restoredLoans = await targetDb.select(targetDb.loans).get();
    final restoredPayments = await targetDb.select(targetDb.payments).get();
    expect(restoredPersons.single.name, 'महेश वर्मा');
    expect(restoredLoans.single.principalPaise, 1000000);
    expect(restoredPayments.single.amountPaise, 200000);
  });

  test('detects corrupted backup files before restore', () async {
    final corruptFile = File(p.join(tempDir.path, 'corrupt.sbak'));
    await corruptFile.writeAsBytes([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]);

    await expectLater(
      () => service.inspectBackupFile(corruptFile),
      throwsA(isA<BackupCorruptedException>()),
    );
  });

  test('auto-backup rotation retains at most the latest 5 backups', () async {
    final db = AppDatabase.forTesting();
    addTearDown(db.close);

    for (int i = 0; i < 7; i++) {
      await service.runAutoBackupWithRotation(
        db: db,
        password: 'RotatePass#2026',
        directory: tempDir,
        timestamp: DateTime(2026, 12, 1 + i),
      );
    }

    final remaining = tempDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.sbak'))
        .toList();
    expect(remaining.length, 5);
  });
}
