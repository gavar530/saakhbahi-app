/// Plain value classes + exception used by AppDatabase.
/// (No dependency on generated code, so this file never needs build_runner.)

/// Thrown for every business-rule violation. UI should switch on [code]
/// and show a localized (Hindi/English) message.
///
/// Codes: loan_not_found, loan_deleted, loan_settled, person_not_found,
/// payment_not_found, invalid_name, invalid_loan, invalid_amount,
/// invalid_date, overpayment, date_before_loan, invalid_attachment,
/// invalid_reminder, peer_not_found, peer_revoked, peer_key_mismatch,
/// invalid_peer, invalid_hash, invalid_payload, duplicate_import,
/// message_not_found, attachment_not_found.
class LedgerException implements Exception {
  const LedgerException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'LedgerException($code): $message';
}

/// Dashboard totals. All amounts are integer paise.
class PortfolioSummary {
  const PortfolioSummary({
    required this.asOf,
    this.toReceivePrincipalPaise = 0,
    this.toReceiveInterestPaise = 0,
    this.toGivePrincipalPaise = 0,
    this.toGiveInterestPaise = 0,
    this.openLoanCount = 0,
    this.overdueLoanCount = 0,
    this.overdueOutstandingPaise = 0,
    this.dueSoonLoanCount = 0,
  });

  final DateTime asOf;
  final int toReceivePrincipalPaise;
  final int toReceiveInterestPaise;
  final int toGivePrincipalPaise;
  final int toGiveInterestPaise;
  final int openLoanCount;
  final int overdueLoanCount;
  final int overdueOutstandingPaise;
  final int dueSoonLoanCount;

  int get toReceiveTotalPaise => toReceivePrincipalPaise + toReceiveInterestPaise;
  int get toGiveTotalPaise => toGivePrincipalPaise + toGiveInterestPaise;

  /// Positive = net money to receive, negative = net money to give.
  int get netPaise => toReceiveTotalPaise - toGiveTotalPaise;
}

/// Net position with one person (only open, non-deleted loans).
class PersonBalance {
  const PersonBalance({
    required this.personId,
    this.receivablePrincipalPaise = 0,
    this.receivableInterestPaise = 0,
    this.payablePrincipalPaise = 0,
    this.payableInterestPaise = 0,
    this.openLoanCount = 0,
    this.overdueLoanCount = 0,
  });

  final int personId;
  final int receivablePrincipalPaise;
  final int receivableInterestPaise;
  final int payablePrincipalPaise;
  final int payableInterestPaise;
  final int openLoanCount;
  final int overdueLoanCount;

  int get receivableTotalPaise => receivablePrincipalPaise + receivableInterestPaise;
  int get payableTotalPaise => payablePrincipalPaise + payableInterestPaise;

  /// Positive = this person owes you, negative = you owe this person.
  int get netPaise => receivableTotalPaise - payableTotalPaise;
  bool get isSettled => openLoanCount == 0;
}

enum LedgerEntryKind { loan, payment }

/// One line of a person's statement (loan created / payment made).
class LedgerEntry {
  const LedgerEntry({
    required this.kind,
    required this.date,
    required this.loanId,
    required this.loanDirection,
    required this.amountPaise,
    this.paymentId,
    this.principalPaise = 0,
    this.interestPaise = 0,
    this.waiverPaise = 0,
    this.note,
    this.paymentMode,
  });

  final LedgerEntryKind kind;
  final DateTime date;
  final int loanId;
  final int? paymentId;

  /// 'given' or 'taken' — direction of the parent loan.
  final String loanDirection;
  final int amountPaise;
  final int principalPaise;
  final int interestPaise;
  final int waiverPaise;
  final String? note;
  final String? paymentMode;
}

/// A reminder row ready to be handed to flutter_local_notifications.
class ScheduledReminder {
  const ScheduledReminder({
    required this.reminderId,
    required this.loanId,
    required this.notificationId,
    required this.offsetDays,
    required this.scheduledAt,
  });

  final int reminderId;
  final int loanId;
  final int notificationId;
  final int offsetDays;
  final DateTime scheduledAt;
}

class ReminderSyncResult {
  const ReminderSyncResult({
    required this.cancelledNotificationIds,
    required this.scheduled,
  });

  /// Cancel these OS notifications.
  final List<int> cancelledNotificationIds;

  /// Schedule these OS notifications.
  final List<ScheduledReminder> scheduled;
}

class PurgeResult {
  const PurgeResult({required this.deletedRows, required this.orphanedFilePaths});

  final int deletedRows;

  /// Encrypted files whose DB rows were purged — delete them from disk.
  final List<String> orphanedFilePaths;
}

class IntegrityReport {
  const IntegrityReport({required this.problems});

  final List<String> problems;
  bool get isOk => problems.isEmpty;
}
