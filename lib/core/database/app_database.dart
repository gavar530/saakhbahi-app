import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import '../money/interest_calculator.dart';
import '../money/loan_ledger_engine.dart';
import '../money/money.dart';
import 'ledger_models.dart';
import 'migrations/migration_manager.dart';
import 'tables.dart';

export 'ledger_models.dart';

part 'app_database.g.dart';

/// Main encrypted SQLite database for SaakhBahi using Drift + SQLite3MultipleCiphers.
///
/// Design rules enforced here:
///  * all money is integer paise;
///  * every multi-step write runs in ONE transaction;
///  * deleting a person cascades to its loans (recycle bin), restoring
///    cascades back; purge removes children first (no FK violations) and
///    reports orphaned encrypted files so the caller can wipe them from disk;
///  * loan.status is a cached value — call [refreshAllLoanStatuses] on app
///    start / resume because "overdue" changes with time, not only on writes.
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

  /// Folder (next to the DB file) holding backups.
  static const String backupFolderName = 'backups';
  static const String _manualBackupPrefix = 'saakhbahi_backup_';

  /// Default reminder offsets in days relative to the due date.
  static const List<int> defaultReminderOffsets = [-7, -3, -1, 0, 1];

  static const int _sqlChunk = 500;
  static const Set<String> _validDirections = {'given', 'taken'};
  static const Set<String> _validEntityTypes = {'person', 'loan', 'payment'};
  static const Set<String> _validFileTypes = {
    'photo',
    'video',
    'audio',
    'document',
    'signature',
  };
  static final RegExp _hexKeyPattern = RegExp(r'^[0-9a-fA-F]{64}$');

  String? _databasePath;

  // ===========================================================================
  // Opening
  // ===========================================================================

  static Future<AppDatabase> openEncrypted({
    required String encryptionKeyHex,
    String fileName = 'saakhbahi_encrypted.db',
  }) async {
    if (!_hexKeyPattern.hasMatch(encryptionKeyHex)) {
      throw ArgumentError(
        'Database encryption key must be 64 hex characters (256-bit).',
      );
    }

    final dir = await getApplicationDocumentsDirectory();
    final dbFile = File(p.join(dir.path, fileName));

    final executor = NativeDatabase.createInBackground(
      dbFile,
      setup: _buildSetup(
        keyHex: encryptionKeyHex,
        databasePath: dbFile.path,
        backupDirPath: p.join(dir.path, backupFolderName),
      ),
    );

    final db = AppDatabase(executor);
    db._databasePath = dbFile.path;
    return db;
  }

  /// Built in a separate static function so the closure captures ONLY plain
  /// strings (safe to send to the background isolate).
  static void Function(sqlite.Database) _buildSetup({
    required String keyHex,
    required String databasePath,
    required String backupDirPath,
  }) {
    return (sqlite.Database rawDb) {
      final cipherCheck = rawDb.select('PRAGMA cipher;');
      if (cipherCheck.isEmpty) {
        throw StateError(
          'SQLite3MultipleCiphers is not loaded. Refusing to open unencrypted database.',
        );
      }
      rawDb.execute("PRAGMA key = \"x'$keyHex'\";");

      // A wrong key / corrupted file fails here, not later in a random query.
      try {
        rawDb.select('SELECT count(*) FROM sqlite_master;');
      } on sqlite.SqliteException catch (e) {
        throw StateError(
          'Database could not be unlocked (wrong key or corrupted file): ${e.message}',
        );
      }

      rawDb.execute('PRAGMA foreign_keys = ON;');
      rawDb.execute('PRAGMA journal_mode = WAL;');
      rawDb.execute('PRAGMA synchronous = NORMAL;');
      rawDb.execute('PRAGMA busy_timeout = 5000;');
      // Never spill temp data to unencrypted temp files; wipe deleted rows.
      rawDb.execute('PRAGMA temp_store = MEMORY;');
      rawDb.execute('PRAGMA secure_delete = ON;');

      // Safety copy BEFORE drift runs any migration.
      final versionRows = rawDb.select('PRAGMA user_version;');
      final storedVersion =
          versionRows.isEmpty ? 0 : ((versionRows.first['user_version'] as int?) ?? 0);
      if (storedVersion > 0 &&
          storedVersion < MigrationManager.currentSchemaVersion) {
        try {
          rawDb.execute('PRAGMA wal_checkpoint(TRUNCATE);');
          MigrationManager.createPreMigrationBackupSync(
            databaseFile: File(databasePath),
            backupDir: Directory(backupDirPath),
            fromVersion: storedVersion,
            toVersion: MigrationManager.currentSchemaVersion,
          );
        } on Exception {
          // Backup is best-effort; the migration itself is non-destructive.
        }
      }
    };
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
          await MigrationManager.installSchemaExtras(this);
        },
        onUpgrade: (Migrator m, int from, int to) async {
          await MigrationManager.runStepMigrations(
            migrator: m,
            database: this,
            from: from,
            to: to,
          );
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  // ===========================================================================
  // Small helpers
  // ===========================================================================

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static String _escapeLike(String input) => input
      .replaceAll('\\', '\\\\')
      .replaceAll('%', '\\%')
      .replaceAll('_', '\\_');

  static Iterable<List<int>> _chunks(List<int> ids) sync* {
    for (var i = 0; i < ids.length; i += _sqlChunk) {
      yield ids.sublist(i, math.min(i + _sqlChunk, ids.length));
    }
  }

  static LoanLedgerSummary _evaluateLoan(
    Loan loan,
    Iterable<Payment> loanPayments,
    DateTime asOf,
  ) {
    return LoanLedgerEngine.evaluate(
      principal: Money(loan.principalPaise),
      transactionDate: loan.transactionDate,
      interestMode: InterestMode.fromDb(loan.interestMode),
      interestType: InterestType.fromDb(loan.interestType),
      interestRateBps: loan.interestRateBps,
      timeCalcMode: TimeCalcMode.fromDb(loan.timeCalcMode),
      dueDate: loan.dueDate,
      payments: loanPayments
          .map(
            (pay) => LedgerPaymentEvent(
              paymentDate: pay.paymentDate,
              amount: Money(pay.amountPaise),
              waiver: Money(pay.waiverPaise),
              allocationMode: PaymentAllocationMode.fromDb(pay.allocationMode),
            ),
          )
          .toList(),
      asOfDate: asOf,
    );
  }

  /// One query (per chunk) for the payments of many loans, ordered for the
  /// ledger engine. Avoids N+1 queries.
  Future<Map<int, List<Payment>>> _paymentsByLoan(List<int> loanIds) async {
    final result = <int, List<Payment>>{};
    for (final chunk in _chunks(loanIds)) {
      final rows = await (select(payments)
            ..where((t) => t.isDeleted.equals(false) & t.loanId.isIn(chunk))
            ..orderBy([
              (t) => OrderingTerm.asc(t.paymentDate),
              (t) => OrderingTerm.asc(t.id),
            ]))
          .get();
      for (final row in rows) {
        (result[row.loanId] ??= <Payment>[]).add(row);
      }
    }
    return result;
  }

  // ===========================================================================
  // User profile & preferences
  // ===========================================================================

  Future<UserProfile?> getUserProfile() =>
      (select(userProfiles)..limit(1)).getSingleOrNull();

  Stream<UserProfile?> watchUserProfile() =>
      (select(userProfiles)..limit(1)).watchSingleOrNull();

  Future<int> upsertUserProfile(UserProfilesCompanion entry) {
    return transaction(() async {
      final existing = await getUserProfile();
      if (existing == null) {
        final id = await into(userProfiles)
            .insert(entry.copyWith(id: const Value.absent()));
        await logAudit(
          entityType: 'user_profile',
          entityId: id,
          action: 'create',
          summary: 'User profile initialized',
        );
        return id;
      }
      await (update(userProfiles)..where((t) => t.id.equals(existing.id))).write(
        entry.copyWith(
          id: const Value.absent(),
          updatedAt: Value(DateTime.now()),
        ),
      );
      await logAudit(
        entityType: 'user_profile',
        entityId: existing.id,
        action: 'update',
        summary: 'User profile updated',
      );
      return existing.id;
    });
  }

  /// The profile is skippable, but preferences must still persist:
  /// this creates the row on first use.
  Future<void> updatePreferences({
    String? languageCode,
    String? themeMode,
    bool? lowRamMode,
  }) async {
    await upsertUserProfile(
      UserProfilesCompanion(
        languageCode:
            languageCode == null ? const Value.absent() : Value(languageCode),
        themeMode: themeMode == null ? const Value.absent() : Value(themeMode),
        lowRamMode: lowRamMode == null ? const Value.absent() : Value(lowRamMode),
      ),
    );
  }

  // ===========================================================================
  // Audit log (append-only)
  // ===========================================================================

  Future<void> logAudit({
    required String entityType,
    required int entityId,
    required String action,
    required String summary,
  }) async {
    final safeSummary = summary.length > 500 ? summary.substring(0, 500) : summary;
    await into(auditLogs).insert(
      AuditLogsCompanion.insert(
        entityType: entityType,
        entityId: entityId,
        action: action,
        summary: safeSummary,
      ),
    );
  }

  Future<List<AuditLog>> getAuditLog({
    String? entityType,
    int? entityId,
    int limit = 200,
  }) {
    final query = select(auditLogs)
      ..where((t) {
        Expression<bool> predicate = const Constant(true);
        if (entityType != null) {
          predicate = predicate & t.entityType.equals(entityType);
        }
        if (entityId != null) {
          predicate = predicate & t.entityId.equals(entityId);
        }
        return predicate;
      })
      ..orderBy([
        (t) => OrderingTerm.desc(t.createdAt),
        (t) => OrderingTerm.desc(t.id),
      ])
      ..limit(limit);
    return query.get();
  }

  /// Deletes audit rows older than [keepDays]. Returns rows removed.
  Future<int> pruneAuditLog({int keepDays = 365}) {
    final cutoff = DateTime.now().subtract(Duration(days: keepDays));
    return (delete(auditLogs)
          ..where((t) => t.createdAt.isSmallerThanValue(cutoff)))
        .go();
  }

  // ===========================================================================
  // People (CRUD + soft delete with cascade)
  // ===========================================================================

  /// Search is done in SQL (name, phones, e-mail, address, shop, father/spouse),
  /// wildcard characters typed by the user are escaped.
  Stream<List<Person>> watchActivePersons({String query = ''}) {
    final trimmed = query.trim();
    final String sql;
    final List<Variable> variables;

    if (trimmed.isEmpty) {
      sql = 'SELECT * FROM persons WHERE is_deleted = 0 '
          'ORDER BY name COLLATE NOCASE ASC, id ASC';
      variables = const <Variable>[];
    } else {
      const searchColumns = [
        'name',
        'phone',
        'alt_phone',
        'email',
        'address',
        'work_or_shop_name',
        'father_or_spouse_name',
      ];
      final pattern = '%${_escapeLike(trimmed)}%';
      final where =
          searchColumns.map((c) => "$c LIKE ? ESCAPE '\\'").join(' OR ');
      sql = 'SELECT * FROM persons WHERE is_deleted = 0 AND ($where) '
          'ORDER BY name COLLATE NOCASE ASC, id ASC';
      variables = List<Variable>.generate(
        searchColumns.length,
        (_) => Variable<String>(pattern),
      );
    }

    return customSelect(sql, variables: variables, readsFrom: {persons})
        .watch()
        .map((rows) => rows.map((row) => persons.map(row.data)).toList());
  }

  Future<Person?> getPersonById(int id) =>
      (select(persons)..where((t) => t.id.equals(id))).getSingleOrNull();

  Stream<Person?> watchPersonById(int id) =>
      (select(persons)..where((t) => t.id.equals(id))).watchSingleOrNull();

  /// Returns an active person with the same phone number, if any
  /// (use before creating a person to warn about duplicates).
  Future<Person?> findActivePersonByPhone(String phone) {
    final normalized = phone.trim();
    if (normalized.isEmpty) return Future.value(null);
    return (select(persons)
          ..where(
            (t) =>
                t.isDeleted.equals(false) &
                (t.phone.equals(normalized) | t.altPhone.equals(normalized)),
          )
          ..limit(1))
        .getSingleOrNull();
  }

  PersonsCompanion _cleanPersonCompanion(
    PersonsCompanion entry, {
    required bool isInsert,
  }) {
    if (!entry.name.present) {
      if (isInsert) {
        throw const LedgerException('invalid_name', 'Person name is required.');
      }
      return entry;
    }
    final name = entry.name.value.trim();
    if (name.isEmpty || name.length > 160) {
      throw const LedgerException(
        'invalid_name',
        'Person name must be 1 to 160 characters.',
      );
    }
    return entry.copyWith(name: Value(name));
  }

  Future<int> createPerson(PersonsCompanion entry) {
    final cleaned = _cleanPersonCompanion(entry, isInsert: true)
        .copyWith(id: const Value.absent());
    return transaction(() async {
      final id = await into(persons).insert(cleaned);
      await logAudit(
        entityType: 'person',
        entityId: id,
        action: 'create',
        summary: 'Person account created',
      );
      return id;
    });
  }

  Future<void> updatePerson(int id, PersonsCompanion entry) {
    final cleaned = _cleanPersonCompanion(entry, isInsert: false).copyWith(
      id: const Value.absent(),
      updatedAt: Value(DateTime.now()),
    );
    return transaction(() async {
      final changed =
          await (update(persons)..where((t) => t.id.equals(id))).write(cleaned);
      if (changed == 0) {
        throw LedgerException('person_not_found', 'Person #$id not found.');
      }
      await logAudit(
        entityType: 'person',
        entityId: id,
        action: 'update',
        summary: 'Person account updated',
      );
    });
  }

  /// Moves the person AND all of its active loans to the 30-day recycle bin
  /// (same timestamp, so [restorePerson] can bring back exactly that set).
  Future<void> softDeletePerson(int id) {
    final now = DateTime.now();
    return transaction(() async {
      final person = await getPersonById(id);
      if (person == null || person.isDeleted) return;

      await (update(persons)..where((t) => t.id.equals(id))).write(
        PersonsCompanion(
          isDeleted: const Value(true),
          deletedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
      await (update(loans)
            ..where((t) => t.personId.equals(id) & t.isDeleted.equals(false)))
          .write(
        LoansCompanion(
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

  /// Restores the person and the loans that were deleted together with it.
  Future<void> restorePerson(int id) {
    return transaction(() async {
      final person = await getPersonById(id);
      if (person == null || !person.isDeleted) return;
      final deletedAt = person.deletedAt;

      await (update(persons)..where((t) => t.id.equals(id))).write(
        PersonsCompanion(
          isDeleted: const Value(false),
          deletedAt: const Value(null),
          updatedAt: Value(DateTime.now()),
        ),
      );

      if (deletedAt != null) {
        await (update(loans)
              ..where(
                (t) =>
                    t.personId.equals(id) &
                    t.isDeleted.equals(true) &
                    t.deletedAt.equals(deletedAt),
              ))
            .write(
          LoansCompanion(
            isDeleted: const Value(false),
            deletedAt: const Value(null),
            updatedAt: Value(DateTime.now()),
          ),
        );
      }
      await refreshAllLoanStatuses();
      await logAudit(
        entityType: 'person',
        entityId: id,
        action: 'restore',
        summary: 'Restored person from recycle bin',
      );
    });
  }

  // ===========================================================================
  // Loans
  // ===========================================================================

  Stream<List<Loan>> watchActiveLoans() {
    final query = select(loans).join([
      innerJoin(persons, persons.id.equalsExp(loans.personId)),
    ])
      ..where(loans.isDeleted.equals(false) & persons.isDeleted.equals(false))
      ..orderBy([
        OrderingTerm.desc(loans.transactionDate),
        OrderingTerm.desc(loans.id),
      ]);
    return query
        .watch()
        .map((rows) => rows.map((row) => row.readTable(loans)).toList());
  }

  Stream<List<Loan>> watchLoansForPerson(int personId) {
    return (select(loans)
          ..where(
            (t) => t.personId.equals(personId) & t.isDeleted.equals(false),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.transactionDate),
            (t) => OrderingTerm.desc(t.id),
          ]))
        .watch();
  }

  Future<Loan?> getLoanById(int id) =>
      (select(loans)..where((t) => t.id.equals(id))).getSingleOrNull();

  Stream<Loan?> watchLoanById(int id) =>
      (select(loans)..where((t) => t.id.equals(id))).watchSingleOrNull();

  void _validateLoanCompanion(LoansCompanion e, {required bool isInsert}) {
    if (isInsert &&
        !(e.personId.present &&
            e.direction.present &&
            e.principalPaise.present &&
            e.transactionDate.present)) {
      throw const LedgerException(
        'invalid_loan',
        'personId, direction, principalPaise and transactionDate are required.',
      );
    }
    if (e.direction.present && !_validDirections.contains(e.direction.value)) {
      throw const LedgerException(
        'invalid_loan',
        "direction must be 'given' or 'taken'.",
      );
    }
    if (e.principalPaise.present && e.principalPaise.value <= 0) {
      throw const LedgerException('invalid_amount', 'Principal must be > 0.');
    }
    if (e.interestRateBps.present && e.interestRateBps.value < 0) {
      throw const LedgerException('invalid_loan', 'Interest rate cannot be negative.');
    }
  }

  void _validateLoanDates(DateTime transactionDate, DateTime? dueDate) {
    if (dueDate != null &&
        _dateOnly(dueDate).isBefore(_dateOnly(transactionDate))) {
      throw const LedgerException(
        'invalid_date',
        'Due date cannot be before the transaction date.',
      );
    }
  }

  Future<int> createLoan(LoansCompanion entry) {
    _validateLoanCompanion(entry, isInsert: true);
    _validateLoanDates(
      entry.transactionDate.value,
      entry.dueDate.present ? entry.dueDate.value : null,
    );
    final cleaned = entry.copyWith(
      id: const Value.absent(),
      closedAt: const Value.absent(),
    );
    return transaction(() async {
      final person = await getPersonById(entry.personId.value);
      if (person == null || person.isDeleted) {
        throw LedgerException(
          'person_not_found',
          'Person #${entry.personId.value} not found or deleted.',
        );
      }
      final id = await into(loans).insert(cleaned);
      // Correct initial status (e.g. due date already in the past).
      await recomputeLoanStatus(id, asOfDate: DateTime.now());
      await logAudit(
        entityType: 'loan',
        entityId: id,
        action: 'create',
        summary: 'Loan entry created',
      );
      return id;
    });
  }

  Future<void> updateLoan(int id, LoansCompanion entry) {
    _validateLoanCompanion(entry, isInsert: false);
    return transaction(() async {
      final existing = await getLoanById(id);
      if (existing == null) {
        throw LedgerException('loan_not_found', 'Loan #$id not found.');
      }
      _validateLoanDates(
        entry.transactionDate.present
            ? entry.transactionDate.value
            : existing.transactionDate,
        entry.dueDate.present ? entry.dueDate.value : existing.dueDate,
      );

      await (update(loans)..where((t) => t.id.equals(id))).write(
        entry.copyWith(
          id: const Value.absent(),
          closedAt: const Value.absent(),
          updatedAt: Value(DateTime.now()),
        ),
      );
      // Amount / rate / dates may have changed -> status is derived data.
      await recomputeLoanStatus(id, asOfDate: DateTime.now());
      if (entry.dueDate.present) {
        await _resyncRemindersIfActive(id);
      }
      await logAudit(
        entityType: 'loan',
        entityId: id,
        action: 'update',
        summary: 'Loan entry updated',
      );
    });
  }

  Future<void> softDeleteLoan(int id) {
    final now = DateTime.now();
    return transaction(() async {
      final loan = await getLoanById(id);
      if (loan == null || loan.isDeleted) return;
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
    });
  }

  /// Restoring a loan also restores its person row when that person is in the
  /// recycle bin (a loan can never be active under a deleted person).
  Future<void> restoreLoan(int id) {
    return transaction(() async {
      final loan = await getLoanById(id);
      if (loan == null || !loan.isDeleted) return;
      await _restoreParentPersonRow(loan.personId);
      await (update(loans)..where((t) => t.id.equals(id))).write(
        LoansCompanion(
          isDeleted: const Value(false),
          deletedAt: const Value(null),
          updatedAt: Value(DateTime.now()),
        ),
      );
      await recomputeLoanStatus(id, asOfDate: DateTime.now());
      await logAudit(
        entityType: 'loan',
        entityId: id,
        action: 'restore',
        summary: 'Restored loan entry from recycle bin',
      );
    });
  }

  Future<void> _restoreParentPersonRow(int personId) async {
    final person = await getPersonById(personId);
    if (person == null || !person.isDeleted) return;
    await (update(persons)..where((t) => t.id.equals(personId))).write(
      PersonsCompanion(
        isDeleted: const Value(false),
        deletedAt: const Value(null),
        updatedAt: Value(DateTime.now()),
      ),
    );
    await logAudit(
      entityType: 'person',
      entityId: personId,
      action: 'restore',
      summary: 'Person restored automatically with a restored loan/payment',
    );
  }

  // ===========================================================================
  // Payments, partial payments, waivers & status re-computation
  // ===========================================================================

  /// Active payments of active loans of active people.
  Stream<List<Payment>> watchActivePayments() {
    final query = select(payments).join([
      innerJoin(loans, loans.id.equalsExp(payments.loanId)),
      innerJoin(persons, persons.id.equalsExp(loans.personId)),
    ])
      ..where(
        payments.isDeleted.equals(false) &
            loans.isDeleted.equals(false) &
            persons.isDeleted.equals(false),
      )
      ..orderBy([
        OrderingTerm.desc(payments.paymentDate),
        OrderingTerm.desc(payments.id),
      ]);
    return query
        .watch()
        .map((rows) => rows.map((row) => row.readTable(payments)).toList());
  }

  Stream<List<Payment>> watchPaymentsForLoan(int loanId) {
    return (select(payments)
          ..where((t) => t.loanId.equals(loanId) & t.isDeleted.equals(false))
          ..orderBy([
            (t) => OrderingTerm.asc(t.paymentDate),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .watch();
  }

  Future<List<Payment>> getPaymentsForLoan(int loanId) {
    return (select(payments)
          ..where((t) => t.loanId.equals(loanId) & t.isDeleted.equals(false))
          ..orderBy([
            (t) => OrderingTerm.asc(t.paymentDate),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .get();
  }

  /// Records a payment (full, partial, or interest waiver), automatically
  /// calculates principal/interest split, and refreshes the parent loan's status.
  ///
  /// Throws [LedgerException] for: invalid amounts, unknown/deleted loan,
  /// payment dated before the loan, settled loan, or (unless
  /// [allowOverpayment]) a payment + waiver larger than the outstanding amount.
  Future<int> recordPayment({
    required int loanId,
    required Money amount,
    required DateTime paymentDate,
    required PaymentAllocationMode allocationMode,
    Money waiver = Money.zero,
    String paymentMode = 'cash',
    String? note,
    bool allowOverpayment = false,
  }) {
    if (amount.paise < 0 || waiver.paise < 0 || (amount.paise == 0 && waiver.paise == 0)) {
      throw const LedgerException(
        'invalid_amount',
        'Amount and waiver must be >= 0 and at least one must be > 0.',
      );
    }
    return transaction(() async {
      final loan = await getLoanById(loanId);
      if (loan == null) {
        throw LedgerException('loan_not_found', 'Loan #$loanId not found.');
      }
      if (loan.isDeleted) {
        throw LedgerException('loan_deleted', 'Loan #$loanId is in the recycle bin.');
      }
      if (_dateOnly(paymentDate).isBefore(_dateOnly(loan.transactionDate))) {
        throw const LedgerException(
          'date_before_loan',
          'Payment date cannot be before the loan date.',
        );
      }

      final existingPayments = await getPaymentsForLoan(loanId);
      final beforeSummary = _evaluateLoan(loan, existingPayments, paymentDate);

      final outstanding = beforeSummary.remainingPrincipal.paise +
          beforeSummary.remainingInterest.paise;
      if (outstanding <= 0) {
        throw LedgerException('loan_settled', 'Loan #$loanId is already settled.');
      }
      if (!allowOverpayment && amount.paise + waiver.paise > outstanding) {
        throw LedgerException(
          'overpayment',
          'Payment + waiver (${amount.paise + waiver.paise} paise) exceeds '
              'the outstanding amount ($outstanding paise).',
        );
      }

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

  /// [loanId] is kept for API compatibility; the payment's own loan is used.
  Future<void> softDeletePayment(int paymentId, int loanId) {
    return transaction(() async {
      final payment = await (select(payments)
            ..where((t) => t.id.equals(paymentId)))
          .getSingleOrNull();
      if (payment == null || payment.isDeleted) return;

      await (update(payments)..where((t) => t.id.equals(paymentId))).write(
        PaymentsCompanion(
          isDeleted: const Value(true),
          deletedAt: Value(DateTime.now()),
        ),
      );
      await recomputeLoanStatus(payment.loanId, asOfDate: DateTime.now());
      await logAudit(
        entityType: 'payment',
        entityId: paymentId,
        action: 'soft_delete',
        summary: 'Moved payment to 30-day recycle bin',
      );
    });
  }

  /// Restores the payment; if its loan (or person) is in the recycle bin they
  /// are restored too, otherwise the payment would stay invisible.
  Future<void> restorePayment(int paymentId, int loanId) {
    return transaction(() async {
      final payment = await (select(payments)
            ..where((t) => t.id.equals(paymentId)))
          .getSingleOrNull();
      if (payment == null || !payment.isDeleted) return;

      final loan = await getLoanById(payment.loanId);
      if (loan == null) {
        throw LedgerException('loan_not_found', 'Loan #${payment.loanId} not found.');
      }
      await _restoreParentPersonRow(loan.personId);
      if (loan.isDeleted) {
        await (update(loans)..where((t) => t.id.equals(loan.id))).write(
          LoansCompanion(
            isDeleted: const Value(false),
            deletedAt: const Value(null),
            updatedAt: Value(DateTime.now()),
          ),
        );
      }
      await (update(payments)..where((t) => t.id.equals(paymentId))).write(
        const PaymentsCompanion(
          isDeleted: Value(false),
          deletedAt: Value(null),
        ),
      );
      await recomputeLoanStatus(payment.loanId, asOfDate: DateTime.now());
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
    final summary = _evaluateLoan(loan, loanPayments, asOfDate);
    await _persistLoanStatus(loan, summary, loanPayments);
    return summary;
  }

  /// Writes status/closed_at only when they actually changed (fewer writes,
  /// fewer needless stream re-emissions).
  Future<bool> _persistLoanStatus(
    Loan loan,
    LoanLedgerSummary summary,
    List<Payment> loanPayments,
  ) async {
    final newStatus = summary.status.dbValue;
    final isPaid = newStatus == 'paid';
    final statusChanged = loan.status != newStatus;
    final closedMismatch = isPaid != (loan.closedAt != null);
    if (!statusChanged && !closedMismatch) return false;

    final DateTime? closedAt = isPaid
        ? (loanPayments.isNotEmpty ? loanPayments.last.paymentDate : DateTime.now())
        : null;
    await (update(loans)..where((t) => t.id.equals(loan.id))).write(
      LoansCompanion(
        status: Value(newStatus),
        closedAt: Value(closedAt),
        updatedAt: Value(DateTime.now()),
      ),
    );
    return true;
  }

  /// "Overdue" appears with the passage of time, not only on writes, so the
  /// cached status goes stale. Call this on app start / resume.
  /// Returns the number of loans whose status changed.
  Future<int> refreshAllLoanStatuses({DateTime? asOfDate}) async {
    final asOf = asOfDate ?? DateTime.now();
    final candidates = await (select(loans)
          ..where((t) => t.isDeleted.equals(false) & t.status.equals('paid').not()))
        .get();
    if (candidates.isEmpty) return 0;

    final byLoan = await _paymentsByLoan(candidates.map((l) => l.id).toList());
    var changed = 0;
    await transaction(() async {
      for (final loan in candidates) {
        final loanPayments = byLoan[loan.id] ?? const <Payment>[];
        try {
          final summary = _evaluateLoan(loan, loanPayments, asOf);
          if (await _persistLoanStatus(loan, summary, loanPayments)) changed++;
        } on Object {
          // One corrupted row must never block the refresh of all others.
          continue;
        }
      }
    });
    return changed;
  }

  Future<LoanLedgerSummary?> getLoanSummary(int loanId, {DateTime? asOfDate}) async {
    final loan = await getLoanById(loanId);
    if (loan == null) return null;
    final loanPayments = await getPaymentsForLoan(loanId);
    return _evaluateLoan(loan, loanPayments, asOfDate ?? DateTime.now());
  }

  /// Live principal/interest/status for the loan-detail screen.
  Stream<LoanLedgerSummary?> watchLoanSummary(int loanId, {DateTime? asOfDate}) {
    return customSelect('SELECT 1', readsFrom: {loans, payments})
        .watch()
        .asyncMap((_) => getLoanSummary(loanId, asOfDate: asOfDate));
  }

  // ===========================================================================
  // Dashboard & reports
  // ===========================================================================

  /// All active loans of active people with their computed ledger summary.
  Future<List<_LoanSnapshot>> _snapshotActiveLoans(DateTime asOf) async {
    final joined = select(loans).join([
      innerJoin(persons, persons.id.equalsExp(loans.personId)),
    ])
      ..where(loans.isDeleted.equals(false) & persons.isDeleted.equals(false));
    final rows = await joined.get();
    final activeLoans = rows.map((row) => row.readTable(loans)).toList();
    final byLoan = await _paymentsByLoan(activeLoans.map((l) => l.id).toList());

    final result = <_LoanSnapshot>[];
    for (final loan in activeLoans) {
      try {
        result.add(
          _LoanSnapshot(
            loan,
            _evaluateLoan(loan, byLoan[loan.id] ?? const <Payment>[], asOf),
          ),
        );
      } on Object {
        // Skip a corrupted row instead of breaking the whole dashboard.
        continue;
      }
    }
    return result;
  }

  Future<PortfolioSummary> getPortfolioSummary({
    DateTime? asOfDate,
    int dueSoonDays = 7,
  }) async {
    final asOf = asOfDate ?? DateTime.now();
    final today = _dateOnly(asOf);
    final soonEnd = DateTime(today.year, today.month, today.day + dueSoonDays, 23, 59, 59);

    var recvPrincipal = 0, recvInterest = 0, givePrincipal = 0, giveInterest = 0;
    var open = 0, overdue = 0, overdueAmount = 0, dueSoon = 0;

    for (final snap in await _snapshotActiveLoans(asOf)) {
      final status = snap.summary.status.dbValue;
      if (status == 'paid') continue;
      final principal = snap.summary.remainingPrincipal.paise;
      final interest = snap.summary.remainingInterest.paise;
      open++;
      if (snap.loan.direction == 'given') {
        recvPrincipal += principal;
        recvInterest += interest;
      } else {
        givePrincipal += principal;
        giveInterest += interest;
      }
      if (status == 'overdue') {
        overdue++;
        overdueAmount += principal + interest;
      } else {
        final due = snap.loan.dueDate;
        if (due != null && !due.isBefore(today) && !due.isAfter(soonEnd)) {
          dueSoon++;
        }
      }
    }

    return PortfolioSummary(
      asOf: asOf,
      toReceivePrincipalPaise: recvPrincipal,
      toReceiveInterestPaise: recvInterest,
      toGivePrincipalPaise: givePrincipal,
      toGiveInterestPaise: giveInterest,
      openLoanCount: open,
      overdueLoanCount: overdue,
      overdueOutstandingPaise: overdueAmount,
      dueSoonLoanCount: dueSoon,
    );
  }

  Stream<PortfolioSummary> watchPortfolioSummary({int dueSoonDays = 7}) {
    return customSelect('SELECT 1', readsFrom: {loans, payments, persons})
        .watch()
        .asyncMap((_) => getPortfolioSummary(dueSoonDays: dueSoonDays));
  }

  /// Net position per person, largest absolute balance first.
  Future<List<PersonBalance>> getPersonBalances({
    DateTime? asOfDate,
    bool includeSettled = false,
  }) async {
    final asOf = asOfDate ?? DateTime.now();
    final acc = <int, List<int>>{};
    // index: 0 recvP, 1 recvI, 2 giveP, 3 giveI, 4 open, 5 overdue

    for (final snap in await _snapshotActiveLoans(asOf)) {
      final row = acc.putIfAbsent(snap.loan.personId, () => List<int>.filled(6, 0));
      final status = snap.summary.status.dbValue;
      if (status == 'paid') continue;
      final principal = snap.summary.remainingPrincipal.paise;
      final interest = snap.summary.remainingInterest.paise;
      if (snap.loan.direction == 'given') {
        row[0] += principal;
        row[1] += interest;
      } else {
        row[2] += principal;
        row[3] += interest;
      }
      row[4]++;
      if (status == 'overdue') row[5]++;
    }

    final result = <PersonBalance>[
      for (final entry in acc.entries)
        if (includeSettled || entry.value[4] > 0)
          PersonBalance(
            personId: entry.key,
            receivablePrincipalPaise: entry.value[0],
            receivableInterestPaise: entry.value[1],
            payablePrincipalPaise: entry.value[2],
            payableInterestPaise: entry.value[3],
            openLoanCount: entry.value[4],
            overdueLoanCount: entry.value[5],
          ),
    ]..sort((a, b) => b.netPaise.abs().compareTo(a.netPaise.abs()));
    return result;
  }

  Stream<List<PersonBalance>> watchPersonBalances({bool includeSettled = false}) {
    return customSelect('SELECT 1', readsFrom: {loans, payments, persons})
        .watch()
        .asyncMap((_) => getPersonBalances(includeSettled: includeSettled));
  }

  /// Loans marked overdue (call [refreshAllLoanStatuses] first for fresh data).
  Stream<List<Loan>> watchOverdueLoans() {
    final query = select(loans).join([
      innerJoin(persons, persons.id.equalsExp(loans.personId)),
    ])
      ..where(
        loans.isDeleted.equals(false) &
            persons.isDeleted.equals(false) &
            loans.status.equals('overdue'),
      )
      ..orderBy([OrderingTerm.asc(loans.dueDate), OrderingTerm.asc(loans.id)]);
    return query
        .watch()
        .map((rows) => rows.map((row) => row.readTable(loans)).toList());
  }

  /// Open loans whose due date falls in [from .. from + days].
  Future<List<Loan>> getLoansDueWithin({int days = 7, DateTime? from}) async {
    final start = _dateOnly(from ?? DateTime.now());
    final end = DateTime(start.year, start.month, start.day + days, 23, 59, 59);
    final query = select(loans).join([
      innerJoin(persons, persons.id.equalsExp(loans.personId)),
    ])
      ..where(
        loans.isDeleted.equals(false) &
            persons.isDeleted.equals(false) &
            loans.status.equals('paid').not() &
            loans.dueDate.isBiggerOrEqualValue(start) &
            loans.dueDate.isSmallerOrEqualValue(end),
      )
      ..orderBy([OrderingTerm.asc(loans.dueDate), OrderingTerm.asc(loans.id)]);
    final rows = await query.get();
    return rows.map((row) => row.readTable(loans)).toList();
  }

  /// Chronological statement (loans + payments) for one person — feed this to
  /// your PDF/share/export code.
  Future<List<LedgerEntry>> getPersonLedgerEntries(int personId) async {
    final personLoans = await (select(loans)
          ..where((t) => t.personId.equals(personId) & t.isDeleted.equals(false)))
        .get();
    if (personLoans.isEmpty) return const <LedgerEntry>[];

    final byLoan = await _paymentsByLoan(personLoans.map((l) => l.id).toList());
    final entries = <LedgerEntry>[];
    for (final loan in personLoans) {
      entries.add(
        LedgerEntry(
          kind: LedgerEntryKind.loan,
          date: loan.transactionDate,
          loanId: loan.id,
          loanDirection: loan.direction,
          amountPaise: loan.principalPaise,
          note: loan.reason,
          paymentMode: loan.paymentMode,
        ),
      );
      for (final pay in byLoan[loan.id] ?? const <Payment>[]) {
        entries.add(
          LedgerEntry(
            kind: LedgerEntryKind.payment,
            date: pay.paymentDate,
            loanId: loan.id,
            paymentId: pay.id,
            loanDirection: loan.direction,
            amountPaise: pay.amountPaise,
            principalPaise: pay.principalAppliedPaise,
            interestPaise: pay.interestAppliedPaise,
            waiverPaise: pay.waiverPaise,
            note: pay.note,
            paymentMode: pay.paymentMode,
          ),
        );
      }
    }
    entries.sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      if (byDate != 0) return byDate;
      final byKind = a.kind.index.compareTo(b.kind.index);
      if (byKind != 0) return byKind;
      return (a.paymentId ?? a.loanId).compareTo(b.paymentId ?? b.loanId);
    });
    return entries;
  }

  // ===========================================================================
  // Reminders (local notifications)
  // ===========================================================================

  /// Deterministic, collision-free notification id for (loan, offset).
  /// offsetDays must be within -31..31. Fits in a 32-bit int for loanId < 33M.
  static int reminderNotificationId(int loanId, int offsetDays) {
    if (offsetDays < -31 || offsetDays > 31) {
      throw ArgumentError.value(offsetDays, 'offsetDays', 'must be within -31..31');
    }
    return loanId * 64 + (offsetDays + 32);
  }

  /// (Re)creates the reminder rows of a loan from its due date.
  /// Offsets / time of day default to the loan's existing reminders, then to
  /// [defaultReminderOffsets] at 09:00. Past times are skipped. Paid, deleted
  /// or due-date-less loans simply get no reminders.
  ///
  /// The result tells your notification layer what to cancel / schedule.
  Future<ReminderSyncResult> syncRemindersForLoan(
    int loanId, {
    List<int>? offsets,
    int? hour,
    int? minute,
    DateTime? now,
  }) {
    return transaction(() async {
      final loan = await getLoanById(loanId);
      if (loan == null) {
        throw LedgerException('loan_not_found', 'Loan #$loanId not found.');
      }

      final existing = await (select(reminders)
            ..where((t) => t.loanId.equals(loanId))
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .get();

      final effectiveOffsets = (offsets ??
              (existing.isNotEmpty
                  ? existing.map((r) => r.offsetDays).toList()
                  : defaultReminderOffsets))
          .toSet()
          .toList()
        ..sort();
      final h = hour ?? (existing.isNotEmpty ? existing.first.scheduledAt.hour : 9);
      final m = minute ?? (existing.isNotEmpty ? existing.first.scheduledAt.minute : 0);
      if (h < 0 || h > 23 || m < 0 || m > 59) {
        throw const LedgerException('invalid_reminder', 'Invalid reminder time.');
      }
      for (final off in effectiveOffsets) {
        if (off < -31 || off > 31) {
          throw const LedgerException(
            'invalid_reminder',
            'Reminder offset must be within -31..31 days.',
          );
        }
      }

      final cancelled = existing
          .where((r) => !r.isFired && !r.isCancelled)
          .map((r) => r.notificationId)
          .toList();
      await (delete(reminders)
            ..where((t) => t.loanId.equals(loanId) & t.isFired.equals(false)))
          .go();

      final scheduled = <ScheduledReminder>[];
      final due = loan.dueDate;
      if (due != null && !loan.isDeleted && loan.status != 'paid') {
        final nowTs = now ?? DateTime.now();
        for (final off in effectiveOffsets) {
          final at = DateTime(due.year, due.month, due.day + off, h, m);
          if (!at.isAfter(nowTs)) continue;
          final notificationId = reminderNotificationId(loanId, off);
          final rowId = await into(reminders).insert(
            RemindersCompanion.insert(
              loanId: loanId,
              scheduledAt: at,
              offsetDays: off,
              notificationId: notificationId,
            ),
          );
          scheduled.add(
            ScheduledReminder(
              reminderId: rowId,
              loanId: loanId,
              notificationId: notificationId,
              offsetDays: off,
              scheduledAt: at,
            ),
          );
        }
      }
      return ReminderSyncResult(
        cancelledNotificationIds: cancelled,
        scheduled: scheduled,
      );
    });
  }

  Future<void> _resyncRemindersIfActive(int loanId) async {
    final active = await (select(reminders)
          ..where(
            (t) =>
                t.loanId.equals(loanId) &
                t.isFired.equals(false) &
                t.isCancelled.equals(false),
          )
          ..limit(1))
        .get();
    if (active.isEmpty) return; // user never had / switched off reminders
    await syncRemindersForLoan(loanId);
  }

  /// User switched reminders off for this loan. Returns notification ids to cancel.
  Future<List<int>> cancelRemindersForLoan(int loanId) {
    return transaction(() async {
      final active = await (select(reminders)
            ..where(
              (t) =>
                  t.loanId.equals(loanId) &
                  t.isFired.equals(false) &
                  t.isCancelled.equals(false),
            ))
          .get();
      if (active.isEmpty) return <int>[];
      await (update(reminders)
            ..where(
              (t) =>
                  t.loanId.equals(loanId) &
                  t.isFired.equals(false) &
                  t.isCancelled.equals(false),
            ))
          .write(const RemindersCompanion(isCancelled: Value(true)));
      return active.map((r) => r.notificationId).toList();
    });
  }

  Future<void> markReminderFired(int notificationId) async {
    await (update(reminders)
          ..where((t) => t.notificationId.equals(notificationId) & t.isFired.equals(false)))
        .write(const RemindersCompanion(isFired: Value(true)));
  }

  Future<List<Reminder>> getRemindersForLoan(int loanId) {
    return (select(reminders)
          ..where((t) => t.loanId.equals(loanId))
          ..orderBy([(t) => OrderingTerm.asc(t.scheduledAt)]))
        .get();
  }

  /// Every reminder that still has to fire: in the future, not fired, not
  /// cancelled, and whose loan is open, active and belongs to an active person.
  /// Use at app start / after reboot / when [watchPendingReminders] emits:
  /// cancel all OS notifications, then schedule this list.
  Future<List<Reminder>> getPendingReminders({DateTime? now}) async {
    final nowTs = now ?? DateTime.now();
    final query = select(reminders).join([
      innerJoin(loans, loans.id.equalsExp(reminders.loanId)),
      innerJoin(persons, persons.id.equalsExp(loans.personId)),
    ])
      ..where(
        reminders.isFired.equals(false) &
            reminders.isCancelled.equals(false) &
            reminders.scheduledAt.isBiggerThanValue(nowTs) &
            loans.isDeleted.equals(false) &
            loans.status.equals('paid').not() &
            persons.isDeleted.equals(false),
      )
      ..orderBy([OrderingTerm.asc(reminders.scheduledAt)]);
    final rows = await query.get();
    return rows.map((row) => row.readTable(reminders)).toList();
  }

  Stream<List<Reminder>> watchPendingReminders() {
    return customSelect('SELECT 1', readsFrom: {reminders, loans, persons})
        .watch()
        .asyncMap((_) => getPendingReminders());
  }

  // ===========================================================================
  // Recycle bin & purge
  // ===========================================================================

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
  /// Returns the number of rows removed. Prefer [purgeExpiredRecycleBinDetailed]
  /// so you can also delete the orphaned encrypted files from disk.
  Future<int> purgeExpiredRecycleBin({DateTime? now}) async {
    final result = await purgeExpiredRecycleBinDetailed(now: now);
    return result.deletedRows;
  }

  Future<PurgeResult> purgeExpiredRecycleBinDetailed({
    DateTime? now,
    Duration retention = const Duration(days: 30),
  }) {
    return _purgeDeleted((now ?? DateTime.now()).subtract(retention));
  }

  /// "Empty recycle bin" button: purge everything that is deleted right now.
  Future<PurgeResult> emptyRecycleBin() {
    return _purgeDeleted(DateTime.now().add(const Duration(seconds: 2)));
  }

  /// Children are removed before parents (no FK violations), loans of a purged
  /// person and payments of a purged loan always go with their parent, and the
  /// paths of their encrypted files are returned for physical deletion.
  Future<PurgeResult> _purgeDeleted(DateTime cutoff) {
    return transaction(() async {
      final personIds = await (selectOnly(persons)
            ..addColumns([persons.id])
            ..where(
              persons.isDeleted.equals(true) &
                  persons.deletedAt.isSmallerThanValue(cutoff),
            ))
          .map((row) => row.read(persons.id)!)
          .get();

      final loanIdSet = <int>{};
      loanIdSet.addAll(
        await (selectOnly(loans)
              ..addColumns([loans.id])
              ..where(
                loans.isDeleted.equals(true) &
                    loans.deletedAt.isSmallerThanValue(cutoff),
              ))
            .map((row) => row.read(loans.id)!)
            .get(),
      );
      for (final chunk in _chunks(personIds)) {
        loanIdSet.addAll(
          await (selectOnly(loans)
                ..addColumns([loans.id])
                ..where(loans.personId.isIn(chunk)))
              .map((row) => row.read(loans.id)!)
              .get(),
        );
      }
      final loanIds = loanIdSet.toList();

      final paymentIdSet = <int>{};
      paymentIdSet.addAll(
        await (selectOnly(payments)
              ..addColumns([payments.id])
              ..where(
                payments.isDeleted.equals(true) &
                    payments.deletedAt.isSmallerThanValue(cutoff),
              ))
            .map((row) => row.read(payments.id)!)
            .get(),
      );
      for (final chunk in _chunks(loanIds)) {
        paymentIdSet.addAll(
          await (selectOnly(payments)
                ..addColumns([payments.id])
                ..where(payments.loanId.isIn(chunk)))
              .map((row) => row.read(payments.id)!)
              .get(),
        );
      }
      final paymentIds = paymentIdSet.toList();

      var deleted = 0;
      final filePaths = <String>[];

      // 1) attachments (polymorphic, no FK) + profile photos of purged people
      Future<void> purgeAttachments(String type, List<int> ids) async {
        for (final chunk in _chunks(ids)) {
          final rows = await (select(attachments)
                ..where((t) => t.entityType.equals(type) & t.entityId.isIn(chunk)))
              .get();
          filePaths.addAll(rows.map((r) => r.encryptedFilePath));
          deleted += await (delete(attachments)
                ..where((t) => t.entityType.equals(type) & t.entityId.isIn(chunk)))
              .go();
        }
      }

      await purgeAttachments('payment', paymentIds);
      await purgeAttachments('loan', loanIds);
      await purgeAttachments('person', personIds);
      for (final chunk in _chunks(personIds)) {
        final rows = await (select(persons)..where((t) => t.id.isIn(chunk))).get();
        for (final row in rows) {
          final photo = row.encryptedPhotoPath;
          if (photo != null && photo.isNotEmpty) filePaths.add(photo);
        }
      }

      // 2) reminders -> payments -> loans -> persons
      for (final chunk in _chunks(loanIds)) {
        deleted += await (delete(reminders)..where((t) => t.loanId.isIn(chunk))).go();
      }
      for (final chunk in _chunks(paymentIds)) {
        deleted += await (delete(payments)..where((t) => t.id.isIn(chunk))).go();
      }
      for (final chunk in _chunks(loanIds)) {
        deleted += await (delete(loans)..where((t) => t.id.isIn(chunk))).go();
      }
      for (final chunk in _chunks(personIds)) {
        deleted += await (delete(persons)..where((t) => t.id.isIn(chunk))).go();
      }

      if (deleted > 0) {
        await logAudit(
          entityType: 'recycle_bin',
          entityId: 0,
          action: 'purge',
          summary: 'Purged $deleted rows from recycle bin',
        );
      }
      return PurgeResult(deletedRows: deleted, orphanedFilePaths: filePaths);
    });
  }

  // ===========================================================================
  // Encrypted attachments
  // ===========================================================================

  Stream<List<Attachment>> watchAttachmentsForEntity(
    String entityType,
    int entityId,
  ) {
    return (select(attachments)
          ..where(
            (t) => t.entityType.equals(entityType) & t.entityId.equals(entityId),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.id),
          ]))
        .watch();
  }

  Future<List<Attachment>> getAttachmentsForEntity(String entityType, int entityId) {
    return (select(attachments)
          ..where(
            (t) => t.entityType.equals(entityType) & t.entityId.equals(entityId),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();
  }

  Future<int> createAttachment(AttachmentsCompanion entry) {
    if (!(entry.entityType.present &&
        entry.entityId.present &&
        entry.fileType.present &&
        entry.sizeBytes.present)) {
      throw const LedgerException(
        'invalid_attachment',
        'entityType, entityId, fileType and sizeBytes are required.',
      );
    }
    if (!_validEntityTypes.contains(entry.entityType.value) ||
        !_validFileTypes.contains(entry.fileType.value) ||
        entry.sizeBytes.value < 0) {
      throw const LedgerException('invalid_attachment', 'Invalid attachment metadata.');
    }
    final cleaned = entry.copyWith(id: const Value.absent());
    return transaction(() async {
      final entityId = entry.entityId.value;
      final bool exists;
      switch (entry.entityType.value) {
        case 'person':
          exists = await getPersonById(entityId) != null;
        case 'loan':
          exists = await getLoanById(entityId) != null;
        default:
          exists = await (select(payments)..where((t) => t.id.equals(entityId)))
                  .getSingleOrNull() !=
              null;
      }
      if (!exists) {
        throw LedgerException(
          'invalid_attachment',
          '${entry.entityType.value} #$entityId does not exist.',
        );
      }
      final id = await into(attachments).insert(cleaned);
      await logAudit(
        entityType: 'attachment',
        entityId: id,
        action: 'create',
        summary: 'Encrypted attachment added',
      );
      return id;
    });
  }

  /// Returns the encrypted file path so the caller can delete the file from
  /// disk (null if the attachment did not exist).
  Future<String?> deleteAttachment(int id) {
    return transaction(() async {
      final row =
          await (select(attachments)..where((t) => t.id.equals(id))).getSingleOrNull();
      if (row == null) return null;
      await (delete(attachments)..where((t) => t.id.equals(id))).go();
      await logAudit(
        entityType: 'attachment',
        entityId: id,
        action: 'delete',
        summary: 'Encrypted attachment removed',
      );
      return row.encryptedFilePath;
    });
  }

  // ===========================================================================
  // Connected peers & .sbahi messages
  // ===========================================================================

  Stream<List<Peer>> watchPeers({bool includeRevoked = true}) {
    return (select(peers)
          ..where((t) => includeRevoked ? const Constant(true) : t.revokedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.displayName)]))
        .watch();
  }

  Future<Peer?> findPeerByEd25519Key(String ed25519B64) => (select(peers)
        ..where((t) => t.publicKeyEd25519.equals(ed25519B64)))
      .getSingleOrNull();

  /// Adds or refreshes a peer.
  ///  * same Ed25519 key but a DIFFERENT X25519 key -> rejected (key substitution);
  ///  * a changed security fingerprint or a reconnect after revocation resets
  ///    `verified` — the user must compare the security code again.
  Future<int> upsertPeer({
    required String displayName,
    required String publicKeyEd25519,
    required String publicKeyX25519,
    required String securityCodeFingerprint,
  }) {
    if (displayName.trim().isEmpty ||
        publicKeyEd25519.trim().isEmpty ||
        publicKeyX25519.trim().isEmpty ||
        securityCodeFingerprint.trim().isEmpty) {
      throw const LedgerException('invalid_peer', 'Peer fields cannot be empty.');
    }
    return transaction(() async {
      final existing = await findPeerByEd25519Key(publicKeyEd25519);
      if (existing != null) {
        if (existing.publicKeyX25519 != publicKeyX25519) {
          throw const LedgerException(
            'peer_key_mismatch',
            'This identity key is already known with a different encryption key.',
          );
        }
        final fingerprintChanged =
            existing.securityCodeFingerprint != securityCodeFingerprint;
        final wasRevoked = existing.revokedAt != null;
        await (update(peers)..where((t) => t.id.equals(existing.id))).write(
          PeersCompanion(
            displayName: Value(displayName.trim()),
            securityCodeFingerprint: Value(securityCodeFingerprint),
            verified: (fingerprintChanged || wasRevoked)
                ? const Value(false)
                : const Value.absent(),
            revokedAt: const Value(null),
          ),
        );
        if (fingerprintChanged || wasRevoked) {
          await logAudit(
            entityType: 'peer',
            entityId: existing.id,
            action: 'reconnect',
            summary: 'Peer reconnected; verification reset',
          );
        }
        return existing.id;
      }
      final id = await into(peers).insert(
        PeersCompanion.insert(
          displayName: displayName.trim(),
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
    });
  }

  Future<void> setPeerVerified(int peerId, bool verified) {
    return transaction(() async {
      final changed = await (update(peers)..where((t) => t.id.equals(peerId)))
          .write(PeersCompanion(verified: Value(verified)));
      if (changed == 0) {
        throw LedgerException('peer_not_found', 'Peer #$peerId not found.');
      }
      await logAudit(
        entityType: 'peer',
        entityId: peerId,
        action: verified ? 'verify' : 'unverify',
        summary: verified ? 'Peer security code verified' : 'Peer verification removed',
      );
    });
  }

  /// Blocks a peer. The row (and its message hashes) is kept on purpose so
  /// old files can never be replayed.
  Future<void> revokePeer(int peerId) {
    return transaction(() async {
      final changed = await (update(peers)..where((t) => t.id.equals(peerId))).write(
        PeersCompanion(revokedAt: Value(DateTime.now()), verified: const Value(false)),
      );
      if (changed == 0) {
        throw LedgerException('peer_not_found', 'Peer #$peerId not found.');
      }
      await logAudit(
        entityType: 'peer',
        entityId: peerId,
        action: 'revoke',
        summary: 'Peer revoked',
      );
    });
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
  }) {
    return _storeMessage(
      direction: 'incoming',
      peerId: peerId,
      payloadJson: payloadJson,
      fileHash: importedFileHash,
    );
  }

  /// Records an exported file so it can never be re-imported as incoming.
  Future<int> recordOutgoingMessage({
    required int peerId,
    required String payloadJson,
    required String exportedFileHash,
  }) {
    return _storeMessage(
      direction: 'outgoing',
      peerId: peerId,
      payloadJson: payloadJson,
      fileHash: exportedFileHash,
      status: 'sent',
    );
  }

  Future<int> _storeMessage({
    required String direction,
    required int peerId,
    required String payloadJson,
    required String fileHash,
    String status = 'pending',
  }) {
    if (fileHash.trim().isEmpty) {
      throw const LedgerException('invalid_hash', 'File hash is required.');
    }
    return transaction(() async {
      final peer =
          await (select(peers)..where((t) => t.id.equals(peerId))).getSingleOrNull();
      if (peer == null) {
        throw LedgerException('peer_not_found', 'Peer #$peerId not found.');
      }
      if (peer.revokedAt != null) {
        throw LedgerException('peer_revoked', 'Peer #$peerId has been revoked.');
      }
      try {
        jsonDecode(payloadJson);
      } on FormatException {
        throw const LedgerException('invalid_payload', 'Payload is not valid JSON.');
      }
      if (await hasImportedFileHash(fileHash)) {
        throw const LedgerException(
          'duplicate_import',
          'This file was already imported/exported (replay blocked).',
        );
      }
      final id = await into(messages).insert(
        MessagesCompanion.insert(
          peerId: peerId,
          direction: direction,
          payloadJson: payloadJson,
          importedFileHash: fileHash,
          status: Value(status),
        ),
      );
      await logAudit(
        entityType: 'message',
        entityId: id,
        action: 'queued_$direction',
        summary: 'Peer message stored ($direction)',
      );
      return id;
    });
  }

  Stream<List<Message>> watchPendingMessages() => (select(messages)
        ..where((t) => t.status.equals('pending'))
        ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
      .watch();

  Stream<List<Message>> watchMessagesForPeer(int peerId) => (select(messages)
        ..where((t) => t.peerId.equals(peerId))
        ..orderBy([
          (t) => OrderingTerm.desc(t.createdAt),
          (t) => OrderingTerm.desc(t.id),
        ]))
      .watch();

  Future<void> updateMessageStatus(int messageId, String status) {
    if (status.trim().isEmpty) {
      throw const LedgerException('invalid_payload', 'Status cannot be empty.');
    }
    return transaction(() async {
      final changed = await (update(messages)..where((t) => t.id.equals(messageId)))
          .write(MessagesCompanion(status: Value(status)));
      if (changed == 0) {
        throw LedgerException('message_not_found', 'Message #$messageId not found.');
      }
      await logAudit(
        entityType: 'message',
        entityId: messageId,
        action: status,
        summary: 'Incoming .sbahi entry marked $status',
      );
    });
  }

  // ===========================================================================
  // Maintenance: integrity check, checkpoint, compact, local backup
  // ===========================================================================

  Future<IntegrityReport> checkIntegrity() async {
    final problems = <String>[];

    for (final row in await customSelect('PRAGMA integrity_check').get()) {
      final text = row.data.values.first?.toString() ?? '';
      if (text != 'ok') problems.add('integrity_check: $text');
    }
    for (final row in await customSelect('PRAGMA foreign_key_check').get()) {
      problems.add(
        'foreign_key_check: ${row.data['table']} rowid=${row.data['rowid']} '
        '-> ${row.data['parent']}',
      );
    }

    Future<void> countCheck(String label, String sql) async {
      final rows = await customSelect(sql).get();
      final count = rows.isEmpty ? 0 : rows.first.read<int>('c');
      if (count > 0) problems.add('$label: $count');
    }

    await countCheck(
      'active loans under a recycled person',
      'SELECT COUNT(*) AS c FROM loans l JOIN persons pr ON pr.id = l.person_id '
          'WHERE l.is_deleted = 0 AND pr.is_deleted = 1',
    );
    await countCheck('attachments without owner', _orphanAttachmentSql('COUNT(*) AS c'));
    return IntegrityReport(problems: problems);
  }

  static String _orphanAttachmentSql(String columns) => '''
SELECT $columns FROM attachments a
WHERE (a.entity_type = 'person' AND NOT EXISTS (SELECT 1 FROM persons x WHERE x.id = a.entity_id))
   OR (a.entity_type = 'loan' AND NOT EXISTS (SELECT 1 FROM loans x WHERE x.id = a.entity_id))
   OR (a.entity_type = 'payment' AND NOT EXISTS (SELECT 1 FROM payments x WHERE x.id = a.entity_id))''';

  /// Removes attachment rows whose owner no longer exists and returns their
  /// encrypted file paths (delete those files from disk).
  Future<List<String>> removeOrphanedAttachments() {
    return transaction(() async {
      final rows = await customSelect(
        _orphanAttachmentSql('a.id AS id, a.encrypted_file_path AS path'),
        readsFrom: {attachments},
      ).get();
      if (rows.isEmpty) return <String>[];
      final ids = rows.map((r) => r.read<int>('id')).toList();
      final paths = rows.map((r) => r.read<String>('path')).toList();
      for (final chunk in _chunks(ids)) {
        await (delete(attachments)..where((t) => t.id.isIn(chunk))).go();
      }
      await logAudit(
        entityType: 'attachment',
        entityId: 0,
        action: 'cleanup',
        summary: 'Removed ${ids.length} orphaned attachment rows',
      );
      return paths;
    });
  }

  /// Flushes the WAL into the main database file.
  Future<void> checkpoint() => customStatement('PRAGMA wal_checkpoint(TRUNCATE)');

  /// Updates query-planner stats and reclaims free space.
  /// Run occasionally (e.g. after emptying the recycle bin), never inside a transaction.
  Future<void> compact() async {
    await customStatement('PRAGMA wal_checkpoint(TRUNCATE)');
    await customStatement('PRAGMA optimize');
    await customStatement('VACUUM');
  }

  /// Copies the (still encrypted) database file to [backupDir]
  /// (default: `<db folder>/backups`) and keeps the newest [keepLast] copies.
  /// Only available for databases opened with [openEncrypted].
  Future<File> createBackupCopy({Directory? backupDir, int keepLast = 7}) async {
    final path = _databasePath;
    if (path == null) {
      throw StateError('createBackupCopy needs a database opened via openEncrypted().');
    }
    final targetDir =
        backupDir ?? Directory(p.join(p.dirname(path), backupFolderName));
    await targetDir.create(recursive: true);
    final target = p.join(
      targetDir.path,
      '$_manualBackupPrefix${DateTime.now().millisecondsSinceEpoch}.db',
    );

    await customStatement('PRAGMA wal_checkpoint(TRUNCATE)');
    // No automatic checkpoint may touch the main file while we copy it.
    await customStatement('PRAGMA wal_autocheckpoint = 0');
    try {
      await File(path).copy(target);
    } finally {
      await customStatement('PRAGMA wal_autocheckpoint = 1000');
    }
    await MigrationManager.pruneBackups(
      dir: targetDir,
      prefix: _manualBackupPrefix,
      keep: keepLast,
    );
    await logAudit(
      entityType: 'database',
      entityId: 0,
      action: 'backup',
      summary: 'Local encrypted backup created',
    );
    return File(target);
  }
}

/// A loan together with its computed ledger summary (internal helper).
class _LoanSnapshot {
  const _LoanSnapshot(this.loan, this.summary);

  final Loan loan;
  final LoanLedgerSummary summary;
}
