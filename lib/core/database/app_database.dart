import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import '../money/interest_calculator.dart';
import '../money/loan_ledger_engine.dart';
import '../money/money.dart';
import 'migrations/migration_manager.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// Main encrypted SQLite database for SaakhBahi using Drift + SQLite3MultipleCiphers.
@DriftDatabase(
  tables: [
    UserProfiles,
    Persons,
    Loans,
    Payments,
    Attachments,
    Reminders,
    Peers,
    Messages,
    AuditLogs,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  static Future<AppDatabase> openEncrypted({
    required String encryptionKeyHex,
    String fileName = 'saakhbahi_encrypted.db',
  }) async {
    if (!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(encryptionKeyHex)) {
      throw ArgumentError(
        'Database encryption key must be 64 hex characters (256-bit).',
      );
    }

    final dir = await getApplicationDocumentsDirectory();
    final dbFile = File(p.join(dir.path, fileName));

    final executor = NativeDatabase.createInBackground(
      dbFile,
      setup: (sqlite.Database rawDb) {
        final cipherCheck = rawDb.select('PRAGMA cipher;');
        if (cipherCheck.isEmpty) {
          throw StateError(
            'SQLite3MultipleCiphers is not loaded. Refusing to open unencrypted database.',
          );
        }
        rawDb.execute("PRAGMA key = \"x'$encryptionKeyHex'\";");
        rawDb.select('SELECT count(*) FROM sqlite_master;');
        rawDb.execute('PRAGMA foreign_keys = ON;');
        rawDb.execute('PRAGMA journal_mode = WAL;');
      },
    );

    return AppDatabase(executor);
  }

  factory AppDatabase.forTesting() {
    return AppDatabase(
      NativeDatabase.memory(
        setup: (rawDb) {
          rawDb.execute('PRAGMA foreign_keys = ON;');
        },
      ),
    );
  }

  @override
  int get schemaVersion => MigrationManager.currentSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          await MigrationManager.runStepMigrations(migrator: m, from: from, to: to);
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  // -------------------------------------------------------------------------
  // User Profile & Audit Log
  // -------------------------------------------------------------------------

  Future<UserProfile?> getUserProfile() =>
      (select(userProfiles)..limit(1)).getSingleOrNull();

  Stream<UserProfile?> watchUserProfile() =>
      (select(userProfiles)..limit(1)).watchSingleOrNull();

  Future<int> upsertUserProfile(UserProfilesCompanion entry) async {
    final existing = await getUserProfile();
    if (existing == null) {
      final id = await into(userProfiles).insert(entry);
      await logAudit(
        entityType: 'user_profile',
        entityId: id,
        action: 'create',
        summary: 'User profile initialized',
      );
      return id;
    }
    await (update(userProfiles)..where((t) => t.id.equals(existing.id))).write(
      entry.copyWith(updatedAt: Value(DateTime.now())),
    );
    await logAudit(
      entityType: 'user_profile',
      entityId: existing.id,
      action: 'update',
      summary: 'User profile updated',
    );
    return existing.id;
  }

  Future<void> logAudit({
    required String entityType,
    required int entityId,
    required String action,
    required String summary,
  }) async {
    await into(auditLogs).insert(
      AuditLogsCompanion.insert(
        entityType: entityType,
        entityId: entityId,
        action: action,
        summary: summary,
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Phase 2: People Management (CRUD + Soft Delete / 30-Day Recycle Bin)
  // -------------------------------------------------------------------------

  Stream<List<Person>> watchActivePersons({String query = ''}) {
    final trimmed = query.trim().toLowerCase();
    return (select(persons)
          ..where((t) => t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch()
        .map((list) {
      if (trimmed.isEmpty) return list;
      return list.where((p) {
        return p.name.toLowerCase().contains(trimmed) ||
            (p.phone?.toLowerCase().contains(trimmed) ?? false) ||
            (p.workOrShopName?.toLowerCase().contains(trimmed) ?? false);
      }).toList();
    });
  }

  Future<Person?> getPersonById(int id) =>
      (select(persons)..where((t) => t.id.equals(id))).getSingleOrNull();

  Stream<Person?> watchPersonById(int id) =>
      (select(persons)..where((t) => t.id.equals(id))).watchSingleOrNull();

  Future<int> createPerson(PersonsCompanion entry) async {
    final id = await into(persons).insert(entry);
    await logAudit(
      entityType: 'person',
      entityId: id,
      action: 'create',
      summary: 'Person account created',
    );
    return id;
  }

  Future<void> updatePerson(int id, PersonsCompanion entry) async {
    await (update(persons)..where((t) => t.id.equals(id))).write(
      entry.copyWith(updatedAt: Value(DateTime.now())),
    );
    await logAudit(
      entityType: 'person',
      entityId: id,
      action: 'update',
      summary: 'Person account updated',
    );
  }

  Future<void> softDeletePerson(int id) async {
    final now = DateTime.now();
    await transaction(() async {
      await (update(persons)..where((t) => t.id.equals(id))).write(
        PersonsCompanion(
          isDeleted: const Value(true),
          deletedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
      await logAudit(
        entityType: 'person',
        entityId: id,
        action: 'soft_delete',
        summary: 'Moved person to 30-day recycle bin',
      );
    });
  }

  Future<void> restorePerson(int id) async {
    await (update(persons)..where((t) => t.id.equals(id))).write(
      PersonsCompanion(
        isDeleted: const Value(false),
        deletedAt: const Value(null),
        updatedAt: Value(DateTime.now()),
      ),
    );
    await logAudit(
      entityType: 'person',
      entityId: id,
      action: 'restore',
      summary: 'Restored person from recycle bin',
    );
  }

  // -------------------------------------------------------------------------
  // Phase 2: Loans & Transactions
  // -------------------------------------------------------------------------

  Stream<List<Loan>> watchActiveLoans() {
    return (select(loans)
          ..where((t) => t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.transactionDate)]))
        .watch();
  }

  Stream<List<Loan>> watchLoansForPerson(int personId) {
    return (select(loans)
          ..where(
            (t) => t.personId.equals(personId) & t.isDeleted.equals(false),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.transactionDate)]))
        .watch();
  }

  Future<Loan?> getLoanById(int id) =>
      (select(loans)..where((t) => t.id.equals(id))).getSingleOrNull();

  Stream<Loan?> watchLoanById(int id) =>
      (select(loans)..where((t) => t.id.equals(id))).watchSingleOrNull();

  Future<int> createLoan(LoansCompanion entry) async {
    final id = await into(loans).insert(entry);
    await logAudit(
      entityType: 'loan',
      entityId: id,
      action: 'create',
      summary: 'Loan entry created',
    );
    return id;
  }

  Future<void> updateLoan(int id, LoansCompanion entry) async {
    await (update(loans)..where((t) => t.id.equals(id))).write(
      entry.copyWith(updatedAt: Value(DateTime.now())),
    );
    await logAudit(
      entityType: 'loan',
      entityId: id,
      action: 'update',
      summary: 'Loan entry updated',
    );
  }

  Future<void> softDeleteLoan(int id) async {
    final now = DateTime.now();
    await (update(loans)..where((t) => t.id.equals(id))).write(
      LoansCompanion(
        isDeleted: const Value(true),
        deletedAt: Value(now),
        updatedAt: Value(now),
      ),
    );
    await logAudit(
      entityType: 'loan',
      entityId: id,
      action: 'soft_delete',
      summary: 'Moved loan entry to 30-day recycle bin',
    );
  }

  Future<void> restoreLoan(int id) async {
    await (update(loans)..where((t) => t.id.equals(id))).write(
      LoansCompanion(
        isDeleted: const Value(false),
        deletedAt: const Value(null),
        updatedAt: Value(DateTime.now()),
      ),
    );
    await logAudit(
      entityType: 'loan',
      entityId: id,
      action: 'restore',
      summary: 'Restored loan entry from recycle bin',
    );
  }

  // -------------------------------------------------------------------------
  // Phase 2: Payments, Partial Payments, Waivers & Status Re-computation
  // -------------------------------------------------------------------------

  Stream<List<Payment>> watchActivePayments() {
    return (select(payments)
          ..where((t) => t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.paymentDate)]))
        .watch();
  }

  Stream<List<Payment>> watchPaymentsForLoan(int loanId) {
    return (select(payments)
          ..where((t) => t.loanId.equals(loanId) & t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.paymentDate)]))
        .watch();
  }

  Future<List<Payment>> getPaymentsForLoan(int loanId) {
    return (select(payments)
          ..where((t) => t.loanId.equals(loanId) & t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.paymentDate)]))
        .get();
  }

  /// Records a payment (full, partial, or interest waiver), automatically
  /// calculates principal/interest split, and refreshes the parent loan's status.
  Future<int> recordPayment({
    required int loanId,
    required Money amount,
    required DateTime paymentDate,
    required PaymentAllocationMode allocationMode,
    Money waiver = Money.zero,
    String paymentMode = 'cash',
    String? note,
  }) async {
    return transaction(() async {
      final loan = await getLoanById(loanId);
      if (loan == null) {
        throw StateError('Loan #$loanId not found.');
      }

      final existingPayments = await getPaymentsForLoan(loanId);
      final beforeSummary = LoanLedgerEngine.evaluate(
        principal: Money(loan.principalPaise),
        transactionDate: loan.transactionDate,
        interestMode: InterestMode.fromDb(loan.interestMode),
        interestType: InterestType.fromDb(loan.interestType),
        interestRateBps: loan.interestRateBps,
        timeCalcMode: TimeCalcMode.fromDb(loan.timeCalcMode),
        dueDate: loan.dueDate,
        payments: existingPayments
            .map(
              (p) => LedgerPaymentEvent(
                paymentDate: p.paymentDate,
                amount: Money(p.amountPaise),
                waiver: Money(p.waiverPaise),
                allocationMode: PaymentAllocationMode.fromDb(p.allocationMode),
              ),
            )
            .toList(),
        asOfDate: paymentDate,
      );

      final split = LoanLedgerEngine.previewPaymentSplit(
        currentRemainingPrincipal: beforeSummary.remainingPrincipal,
        currentRemainingInterest: beforeSummary.remainingInterest,
        paymentAmount: amount,
        waiverAmount: waiver,
        allocationMode: allocationMode,
      );

      final paymentId = await into(payments).insert(
        PaymentsCompanion.insert(
          loanId: loanId,
          amountPaise: amount.paise,
          paymentDate: paymentDate,
          allocationMode: Value(allocationMode.dbValue),
          principalAppliedPaise: Value(split.principalApplied.paise),
          interestAppliedPaise: Value(split.interestApplied.paise),
          waiverPaise: Value(split.waiverApplied.paise),
          paymentMode: Value(paymentMode),
          note: Value(note),
        ),
      );

      await recomputeLoanStatus(loanId, asOfDate: DateTime.now());
      await logAudit(
        entityType: 'payment',
        entityId: paymentId,
        action: 'create',
        summary: 'Payment recorded for loan #$loanId',
      );
      return paymentId;
    });
  }

  Future<void> softDeletePayment(int paymentId, int loanId) async {
    await transaction(() async {
      await (update(payments)..where((t) => t.id.equals(paymentId))).write(
        PaymentsCompanion(
          isDeleted: const Value(true),
          deletedAt: Value(DateTime.now()),
        ),
      );
      await recomputeLoanStatus(loanId, asOfDate: DateTime.now());
      await logAudit(
        entityType: 'payment',
        entityId: paymentId,
        action: 'soft_delete',
        summary: 'Moved payment to 30-day recycle bin',
      );
    });
  }

  Future<void> restorePayment(int paymentId, int loanId) async {
    await transaction(() async {
      await (update(payments)..where((t) => t.id.equals(paymentId))).write(
        const PaymentsCompanion(
          isDeleted: Value(false),
          deletedAt: Value(null),
        ),
      );
      await recomputeLoanStatus(loanId, asOfDate: DateTime.now());
      await logAudit(
        entityType: 'payment',
        entityId: paymentId,
        action: 'restore',
        summary: 'Restored payment from recycle bin',
      );
    });
  }

  Future<LoanLedgerSummary?> recomputeLoanStatus(
    int loanId, {
    required DateTime asOfDate,
  }) async {
    final loan = await getLoanById(loanId);
    if (loan == null) return null;
    final loanPayments = await getPaymentsForLoan(loanId);
    final summary = LoanLedgerEngine.evaluate(
      principal: Money(loan.principalPaise),
      transactionDate: loan.transactionDate,
      interestMode: InterestMode.fromDb(loan.interestMode),
      interestType: InterestType.fromDb(loan.interestType),
      interestRateBps: loan.interestRateBps,
      timeCalcMode: TimeCalcMode.fromDb(loan.timeCalcMode),
      dueDate: loan.dueDate,
      payments: loanPayments
          .map(
            (p) => LedgerPaymentEvent(
              paymentDate: p.paymentDate,
              amount: Money(p.amountPaise),
              waiver: Money(p.waiverPaise),
              allocationMode: PaymentAllocationMode.fromDb(p.allocationMode),
            ),
          )
          .toList(),
      asOfDate: asOfDate,
    );

    await (update(loans)..where((t) => t.id.equals(loanId))).write(
      LoansCompanion(
        status: Value(summary.status.dbValue),
        updatedAt: Value(DateTime.now()),
      ),
    );
    return summary;
  }

  // -------------------------------------------------------------------------
  // 30-Day Recycle Bin Queries & Auto-Purge
  // -------------------------------------------------------------------------

  Stream<List<Person>> watchDeletedPersons() => (select(persons)
        ..where((t) => t.isDeleted.equals(true))
        ..orderBy([(t) => OrderingTerm.desc(t.deletedAt)]))
      .watch();

  Stream<List<Loan>> watchDeletedLoans() => (select(loans)
        ..where((t) => t.isDeleted.equals(true))
        ..orderBy([(t) => OrderingTerm.desc(t.deletedAt)]))
      .watch();

  Stream<List<Payment>> watchDeletedPayments() => (select(payments)
        ..where((t) => t.isDeleted.equals(true))
        ..orderBy([(t) => OrderingTerm.desc(t.deletedAt)]))
      .watch();

  /// Permanently purges items that have stayed in Recycle Bin for more than 30 days.
  Future<int> purgeExpiredRecycleBin({DateTime? now}) async {
    final cutoff = (now ?? DateTime.now()).subtract(const Duration(days: 30));
    int count = 0;
    await transaction(() async {
      count += await (delete(payments)
            ..where(
              (t) =>
                  t.isDeleted.equals(true) &
                  t.deletedAt.isSmallerThanValue(cutoff),
            ))
          .go();
      count += await (delete(loans)
            ..where(
              (t) =>
                  t.isDeleted.equals(true) &
                  t.deletedAt.isSmallerThanValue(cutoff),
            ))
          .go();
      count += await (delete(persons)
            ..where(
              (t) =>
                  t.isDeleted.equals(true) &
                  t.deletedAt.isSmallerThanValue(cutoff),
            ))
          .go();
    });
    return count;
  }

  // -------------------------------------------------------------------------
  // Phase 3: Encrypted Attachments DAO
  // -------------------------------------------------------------------------

  Stream<List<Attachment>> watchAttachmentsForEntity(
    String entityType,
    int entityId,
  ) {
    return (select(attachments)
          ..where(
            (t) => t.entityType.equals(entityType) & t.entityId.equals(entityId),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Future<int> createAttachment(AttachmentsCompanion entry) async {
    final id = await into(attachments).insert(entry);
    await logAudit(
      entityType: 'attachment',
      entityId: id,
      action: 'create',
      summary: 'Encrypted attachment added',
    );
    return id;
  }

  Future<void> deleteAttachment(int id) async {
    await (delete(attachments)..where((t) => t.id.equals(id))).go();
    await logAudit(
      entityType: 'attachment',
      entityId: id,
      action: 'delete',
      summary: 'Encrypted attachment removed',
    );
  }

  // -------------------------------------------------------------------------
  // Phase 6: Connected Peers & .sbahi Messages DAO
  // -------------------------------------------------------------------------

  Stream<List<Peer>> watchPeers() =>
      (select(peers)..orderBy([(t) => OrderingTerm.asc(t.displayName)])).watch();

  Future<Peer?> findPeerByEd25519Key(String ed25519B64) => (select(peers)
        ..where((t) => t.publicKeyEd25519.equals(ed25519B64)))
      .getSingleOrNull();

  Future<int> upsertPeer({
    required String displayName,
    required String publicKeyEd25519,
    required String publicKeyX25519,
    required String securityCodeFingerprint,
  }) async {
    final existing = await findPeerByEd25519Key(publicKeyEd25519);
    if (existing != null) {
      await (update(peers)..where((t) => t.id.equals(existing.id))).write(
        PeersCompanion(
          displayName: Value(displayName),
          securityCodeFingerprint: Value(securityCodeFingerprint),
        ),
      );
      return existing.id;
    }
    final id = await into(peers).insert(
      PeersCompanion.insert(
        displayName: displayName,
        publicKeyEd25519: publicKeyEd25519,
        publicKeyX25519: publicKeyX25519,
        securityCodeFingerprint: securityCodeFingerprint,
      ),
    );
    await logAudit(
      entityType: 'peer',
      entityId: id,
      action: 'connect',
      summary: 'Connected peer via QR public key exchange',
    );
    return id;
  }

  Future<void> setPeerVerified(int peerId, bool verified) async {
    await (update(peers)..where((t) => t.id.equals(peerId))).write(
      PeersCompanion(verified: Value(verified)),
    );
  }

  Future<bool> hasImportedFileHash(String hashHex) async {
    final row = await (select(messages)
          ..where((t) => t.importedFileHash.equals(hashHex)))
        .getSingleOrNull();
    return row != null;
  }

  Future<int> queueIncomingMessage({
    required int peerId,
    required String payloadJson,
    required String importedFileHash,
  }) async {
    return into(messages).insert(
      MessagesCompanion.insert(
        peerId: peerId,
        direction: 'incoming',
        payloadJson: payloadJson,
        importedFileHash: importedFileHash,
      ),
    );
  }

  Stream<List<Message>> watchPendingMessages() => (select(messages)
        ..where((t) => t.status.equals('pending'))
        ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
      .watch();

  Future<void> updateMessageStatus(int messageId, String status) async {
    await (update(messages)..where((t) => t.id.equals(messageId))).write(
      MessagesCompanion(status: Value(status)),
    );
    await logAudit(
      entityType: 'message',
      entityId: messageId,
      action: status,
      summary: 'Incoming .sbahi entry marked $status',
    );
  }
}
