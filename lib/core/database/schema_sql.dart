/// Hand-written SQL objects: indexes + integrity triggers.
///
/// Why raw SQL instead of @TableIndex?  The very same statements are used for
/// fresh installs (onCreate) and for upgrades (onUpgrade), so a user who
/// upgrades ends up with *exactly* the same schema as a new install.
/// Every statement is idempotent (`IF NOT EXISTS`) and is run on every
/// create/upgrade by MigrationManager.installSchemaExtras().
class SchemaSql {
  SchemaSql._();

  // ---------------------------------------------------------------------------
  // Indexes — every hot WHERE / JOIN / ORDER BY column of the DAO queries.
  // ---------------------------------------------------------------------------
  static const List<String> indexes = [
    '''CREATE INDEX IF NOT EXISTS idx_persons_active_name ON persons (is_deleted, name)''',
    '''CREATE INDEX IF NOT EXISTS idx_persons_deleted_at ON persons (is_deleted, deleted_at)''',
    '''CREATE INDEX IF NOT EXISTS idx_loans_person ON loans (person_id, is_deleted)''',
    '''CREATE INDEX IF NOT EXISTS idx_loans_status_due ON loans (is_deleted, status, due_date)''',
    '''CREATE INDEX IF NOT EXISTS idx_loans_txn_date ON loans (is_deleted, transaction_date)''',
    '''CREATE INDEX IF NOT EXISTS idx_loans_deleted_at ON loans (is_deleted, deleted_at)''',
    '''CREATE INDEX IF NOT EXISTS idx_payments_loan ON payments (loan_id, is_deleted, payment_date)''',
    '''CREATE INDEX IF NOT EXISTS idx_payments_deleted_at ON payments (is_deleted, deleted_at)''',
    '''CREATE INDEX IF NOT EXISTS idx_attachments_entity ON attachments (entity_type, entity_id)''',
    '''CREATE INDEX IF NOT EXISTS idx_reminders_loan ON reminders (loan_id)''',
    '''CREATE INDEX IF NOT EXISTS idx_reminders_pending ON reminders (is_fired, is_cancelled, scheduled_at)''',
    '''CREATE INDEX IF NOT EXISTS idx_reminders_notification ON reminders (notification_id)''',
    '''CREATE INDEX IF NOT EXISTS idx_messages_peer ON messages (peer_id, created_at)''',
    '''CREATE INDEX IF NOT EXISTS idx_messages_status ON messages (status, created_at)''',
    '''CREATE INDEX IF NOT EXISTS idx_audit_entity ON audit_log (entity_type, entity_id, created_at)''',
    '''CREATE INDEX IF NOT EXISTS idx_audit_created ON audit_log (created_at)''',
  ];

  // ---------------------------------------------------------------------------
  // Integrity triggers — the database itself refuses bad data, even if a bug
  // in the UI / sync layer tries to write it.
  // ---------------------------------------------------------------------------
  static const List<String> triggers = [
    // --- loans ---------------------------------------------------------------
    '''CREATE TRIGGER IF NOT EXISTS trg_loans_validate_insert
BEFORE INSERT ON loans
FOR EACH ROW
WHEN NEW.principal_paise <= 0
  OR NEW.direction NOT IN ('given', 'taken')
  OR NEW.interest_rate_bps < 0
BEGIN
  SELECT RAISE(ABORT, 'invalid_loan: direction must be given/taken, principal must be > 0, rate must be >= 0');
END''',
    '''CREATE TRIGGER IF NOT EXISTS trg_loans_validate_update
BEFORE UPDATE OF principal_paise, direction, interest_rate_bps ON loans
FOR EACH ROW
WHEN NEW.principal_paise <= 0
  OR NEW.direction NOT IN ('given', 'taken')
  OR NEW.interest_rate_bps < 0
BEGIN
  SELECT RAISE(ABORT, 'invalid_loan: direction must be given/taken, principal must be > 0, rate must be >= 0');
END''',
    '''CREATE TRIGGER IF NOT EXISTS trg_loans_person_active
BEFORE INSERT ON loans
FOR EACH ROW
WHEN (SELECT is_deleted FROM persons WHERE id = NEW.person_id) = 1
BEGIN
  SELECT RAISE(ABORT, 'invalid_loan: person is in the recycle bin');
END''',

    // --- payments --------------------------------------------------------------
    '''CREATE TRIGGER IF NOT EXISTS trg_payments_validate_insert
BEFORE INSERT ON payments
FOR EACH ROW
WHEN NEW.amount_paise < 0
  OR NEW.waiver_paise < 0
  OR NEW.principal_applied_paise < 0
  OR NEW.interest_applied_paise < 0
  OR (NEW.amount_paise = 0 AND NEW.waiver_paise = 0)
BEGIN
  SELECT RAISE(ABORT, 'invalid_payment: amounts must be >= 0 and amount or waiver must be > 0');
END''',
    '''CREATE TRIGGER IF NOT EXISTS trg_payments_loan_active
BEFORE INSERT ON payments
FOR EACH ROW
WHEN (SELECT is_deleted FROM loans WHERE id = NEW.loan_id) = 1
BEGIN
  SELECT RAISE(ABORT, 'invalid_payment: loan is in the recycle bin');
END''',

    // --- user profile: exactly one row ------------------------------------------
    '''CREATE TRIGGER IF NOT EXISTS trg_user_profile_single
BEFORE INSERT ON user_profile
FOR EACH ROW
WHEN (SELECT COUNT(*) FROM user_profile) >= 1
BEGIN
  SELECT RAISE(ABORT, 'single_profile: only one user profile row is allowed');
END''',

    // --- peers: public keys can never be swapped -----------------------------------
    '''CREATE TRIGGER IF NOT EXISTS trg_peers_keys_immutable
BEFORE UPDATE OF public_key_ed25519, public_key_x25519 ON peers
FOR EACH ROW
WHEN NEW.public_key_ed25519 IS NOT OLD.public_key_ed25519
  OR NEW.public_key_x25519 IS NOT OLD.public_key_x25519
BEGIN
  SELECT RAISE(ABORT, 'peer_keys_immutable: a peer public key can never be changed');
END''',

    // --- messages: only status may change after import --------------------------------
    '''CREATE TRIGGER IF NOT EXISTS trg_messages_immutable
BEFORE UPDATE OF peer_id, direction, payload_json, imported_file_hash ON messages
FOR EACH ROW
WHEN NEW.peer_id IS NOT OLD.peer_id
  OR NEW.direction IS NOT OLD.direction
  OR NEW.payload_json IS NOT OLD.payload_json
  OR NEW.imported_file_hash IS NOT OLD.imported_file_hash
BEGIN
  SELECT RAISE(ABORT, 'message_immutable: only status can change after a message is stored');
END''',

    // --- audit log: append-only (pruning by DELETE is still allowed) -------------------
    '''CREATE TRIGGER IF NOT EXISTS trg_audit_log_append_only
BEFORE UPDATE ON audit_log
FOR EACH ROW
BEGIN
  SELECT RAISE(ABORT, 'audit_log_append_only: audit rows cannot be edited');
END''',
  ];

  /// Everything, in install order (indexes first, triggers after).
  static const List<String> all = [...indexes, ...triggers];
}
