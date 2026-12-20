import 'package:drift/drift.dart';

// =============================================================================
// SaakhBahi — Drift table definitions (schema v2)
//
// v1 -> v2 changes (all non-destructive, applied by MigrationManager):
//   • loans.closed_at   : date the loan became fully settled (null while open)
//   • peers.revoked_at  : peer revoked without deleting message history
//                         (message hashes must stay, they give replay protection)
// Indexes and integrity triggers live in schema_sql.dart (single source of
// truth, installed on create AND on every upgrade).
//
// After editing this file run:
//   dart run build_runner build --delete-conflicting-outputs
// =============================================================================

/// 1. User's optional personal profile and app preferences (single row).
class UserProfiles extends Table {
  @override
  String get tableName => 'user_profile';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get fullName => text().nullable()();
  TextColumn get phone => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get encryptedPhotoPath => text().nullable()();
  TextColumn get languageCode => text().withDefault(const Constant('hi'))();
  TextColumn get themeMode => text().withDefault(const Constant('dark'))();
  BoolColumn get lowRamMode => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

/// 2. Individual ledger accounts (borrowers / lenders).
class Persons extends Table {
  @override
  String get tableName => 'persons';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 160)();
  TextColumn get phone => text().nullable()();
  TextColumn get altPhone => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get encryptedPhotoPath => text().nullable()();
  TextColumn get fatherOrSpouseName => text().nullable()();
  TextColumn get workOrShopName => text().nullable()();
  TextColumn get guarantorName => text().nullable()();
  TextColumn get guarantorPhone => text().nullable()();
  TextColumn get witnessName => text().nullable()();
  TextColumn get witnessPhone => text().nullable()();
  TextColumn get privateNotes => text().nullable()();
  TextColumn get detailedProfileJson => text().nullable()();
  BoolColumn get idConsentRecorded => boolean().withDefault(const Constant(false))();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

/// 3. Loans / credit transactions — all amounts stored in integer paise.
class Loans extends Table {
  @override
  String get tableName => 'loans';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get personId => integer().references(Persons, #id)();

  /// 'given' (पैसा दिया - to receive) or 'taken' (पैसा लिया - to give)
  TextColumn get direction => text()();

  /// Principal amount strictly in integer paise (₹100 = 10000 paise).
  IntColumn get principalPaise => integer()();
  DateTimeColumn get transactionDate => dateTime()();
  TextColumn get reason => text().nullable()();

  /// 'none', 'rupees_per_100_per_month', 'annual_percent'
  TextColumn get interestMode => text().withDefault(const Constant('none'))();

  /// 'simple' or 'compound'
  TextColumn get interestType => text().withDefault(const Constant('simple'))();

  /// Interest rate in basis points (1% or ₹1/₹100 = 100 bps; ₹2/₹100 = 200 bps).
  IntColumn get interestRateBps => integer().withDefault(const Constant(0))();

  /// 'days' or 'full_months'
  TextColumn get timeCalcMode => text().withDefault(const Constant('days'))();
  DateTimeColumn get dueDate => dateTime().nullable()();

  /// 'cash', 'upi', 'bank'
  TextColumn get paymentMode => text().withDefault(const Constant('cash'))();
  TextColumn get collateralDesc => text().nullable()();
  TextColumn get witnessName => text().nullable()();

  /// 'pending', 'partially_paid', 'overdue', 'paid'
  /// (derived value — maintained by AppDatabase.recomputeLoanStatus /
  /// refreshAllLoanStatuses, never edit by hand)
  TextColumn get status => text().withDefault(const Constant('pending'))();

  /// v2: date the loan became fully settled. Null while the loan is open.
  DateTimeColumn get closedAt => dateTime().nullable()();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

/// 4. Repayments, partial payments, and interest waivers (integer paise).
class Payments extends Table {
  @override
  String get tableName => 'payments';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get loanId => integer().references(Loans, #id)();
  IntColumn get amountPaise => integer()();
  DateTimeColumn get paymentDate => dateTime()();

  /// 'interest_first' or 'principal_first'
  TextColumn get allocationMode =>
      text().withDefault(const Constant('interest_first'))();
  IntColumn get principalAppliedPaise => integer().withDefault(const Constant(0))();
  IntColumn get interestAppliedPaise => integer().withDefault(const Constant(0))();
  IntColumn get waiverPaise => integer().withDefault(const Constant(0))();
  TextColumn get paymentMode => text().withDefault(const Constant('cash'))();
  TextColumn get note => text().nullable()();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// 5. Encrypted file attachments (photos, videos, audio notes, documents, signatures).
class Attachments extends Table {
  @override
  String get tableName => 'attachments';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get entityType => text()(); // 'person', 'loan', 'payment'
  IntColumn get entityId => integer()();
  TextColumn get fileType => text()(); // 'photo', 'video', 'audio', 'document', 'signature'
  TextColumn get encryptedFilePath => text()();
  TextColumn get originalFileName => text()();
  TextColumn get mimeType => text()();
  IntColumn get sizeBytes => integer()();
  TextColumn get sha256Checksum => text()();
  BoolColumn get consentGiven => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// 6. Local notification reminders for loan due dates.
///
/// notification_id is deterministic: AppDatabase.reminderNotificationId(loanId, offsetDays).
class Reminders extends Table {
  @override
  String get tableName => 'reminders';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get loanId => integer().references(Loans, #id)();
  DateTimeColumn get scheduledAt => dateTime()();
  IntColumn get offsetDays => integer()(); // -7, -3, -1, 0, +1
  IntColumn get notificationId => integer()();
  BoolColumn get isFired => boolean().withDefault(const Constant(false))();
  BoolColumn get isCancelled => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// 7. Connected SaakhBahi peers via QR public key exchange (Phase 6).
class Peers extends Table {
  @override
  String get tableName => 'peers';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get displayName => text()();
  TextColumn get publicKeyEd25519 => text()();
  TextColumn get publicKeyX25519 => text()();
  TextColumn get securityCodeFingerprint => text()();
  BoolColumn get verified => boolean().withDefault(const Constant(false))();

  /// v2: set when the peer is revoked. Rows are never deleted because
  /// messages.imported_file_hash must survive (replay protection).
  DateTimeColumn get revokedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// 8. Imported/exported encrypted .sbahi messages with replay protection.
class Messages extends Table {
  @override
  String get tableName => 'messages';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get peerId => integer().references(Peers, #id)();
  TextColumn get direction => text()(); // 'incoming', 'outgoing'
  TextColumn get payloadJson => text()();
  TextColumn get importedFileHash => text().unique()();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// 9. Sanitized local audit log for every create/edit/delete action (append-only).
class AuditLogs extends Table {
  @override
  String get tableName => 'audit_log';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get entityType => text()();
  IntColumn get entityId => integer()();
  TextColumn get action => text()();
  TextColumn get summary => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}
