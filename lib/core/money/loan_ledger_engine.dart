import 'interest_calculator.dart';
import 'money.dart';

enum PaymentAllocationMode {
  interestFirst('interest_first'),
  principalFirst('principal_first');

  final String dbValue;
  const PaymentAllocationMode(this.dbValue);

  static PaymentAllocationMode fromDb(String value) {
    return PaymentAllocationMode.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => PaymentAllocationMode.interestFirst,
    );
  }
}

enum LoanAccountStatus {
  pending('pending'),
  partiallyPaid('partially_paid'),
  overdue('overdue'),
  paid('paid');

  final String dbValue;
  const LoanAccountStatus(this.dbValue);

  static LoanAccountStatus fromDb(String value) {
    return LoanAccountStatus.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => LoanAccountStatus.pending,
    );
  }
}

class LedgerPaymentEvent {
  final DateTime paymentDate;
  final Money amount;
  final Money waiver;
  final PaymentAllocationMode allocationMode;

  const LedgerPaymentEvent({
    required this.paymentDate,
    required this.amount,
    this.waiver = Money.zero,
    this.allocationMode = PaymentAllocationMode.interestFirst,
  });
}

class PaymentSplitResult {
  final Money principalApplied;
  final Money interestApplied;
  final Money waiverApplied;

  const PaymentSplitResult({
    required this.principalApplied,
    required this.interestApplied,
    required this.waiverApplied,
  });
}

class LoanLedgerSummary {
  final Money originalPrincipal;
  final Money remainingPrincipal;
  final Money totalInterestAccrued;
  final Money totalInterestPaid;
  final Money totalWaiver;
  final Money totalPrincipalPaid;
  final Money remainingInterest;
  final LoanAccountStatus status;

  const LoanLedgerSummary({
    required this.originalPrincipal,
    required this.remainingPrincipal,
    required this.totalInterestAccrued,
    required this.totalInterestPaid,
    required this.totalWaiver,
    required this.totalPrincipalPaid,
    required this.remainingInterest,
    required this.status,
  });

  Money get totalPaid => totalPrincipalPaid + totalInterestPaid;
  Money get totalOutstanding => remainingPrincipal + remainingInterest;
}

/// Computes exact running principal, accrued interest, partial-payment splits,
/// interest waivers, and account status chronologically using integer paise.
class LoanLedgerEngine {
  /// Previews how a new payment + optional waiver will split between
  /// remaining interest and remaining principal.
  static PaymentSplitResult previewPaymentSplit({
    required Money currentRemainingPrincipal,
    required Money currentRemainingInterest,
    required Money paymentAmount,
    Money waiverAmount = Money.zero,
    required PaymentAllocationMode allocationMode,
  }) {
    int remP = currentRemainingPrincipal.paise.clamp(0, 1 << 62);
    int remI = currentRemainingInterest.paise.clamp(0, 1 << 62);

    // 1. Apply interest waiver/discount first to remaining interest, then principal if needed.
    int waiverLeft = waiverAmount.paise.clamp(0, 1 << 62);
    final int waiverToI = waiverLeft < remI ? waiverLeft : remI;
    remI -= waiverToI;
    waiverLeft -= waiverToI;
    final int waiverToP = waiverLeft < remP ? waiverLeft : remP;
    remP -= waiverToP;
    final int totalWaiverApplied = waiverToI + waiverToP;

    // 2. Allocate cash/UPI/bank payment according to chosen allocation rule.
    int payLeft = paymentAmount.paise.clamp(0, 1 << 62);
    int appliedI = 0;
    int appliedP = 0;

    if (allocationMode == PaymentAllocationMode.interestFirst) {
      appliedI = payLeft < remI ? payLeft : remI;
      payLeft -= appliedI;
      appliedP = payLeft < remP ? payLeft : remP;
    } else {
      appliedP = payLeft < remP ? payLeft : remP;
      payLeft -= appliedP;
      appliedI = payLeft < remI ? payLeft : remI;
    }

    return PaymentSplitResult(
      principalApplied: Money(appliedP),
      interestApplied: Money(appliedI),
      waiverApplied: Money(totalWaiverApplied),
    );
  }

  /// Replays all chronological payments and computes exact balances as of [asOfDate].
  static LoanLedgerSummary evaluate({
    required Money principal,
    required DateTime transactionDate,
    required InterestMode interestMode,
    required InterestType interestType,
    required int interestRateBps,
    required TimeCalcMode timeCalcMode,
    DateTime? dueDate,
    required List<LedgerPaymentEvent> payments,
    required DateTime asOfDate,
  }) {
    final sorted = [...payments]
      ..sort((a, b) => a.paymentDate.compareTo(b.paymentDate));

    int remPrincipal = principal.paise;
    int remInterest = 0;
    int totalInterestAccrued = 0;
    int totalPrincipalPaid = 0;
    int totalInterestPaid = 0;
    int totalWaiver = 0;

    DateTime cursorDate = transactionDate;

    for (final event in sorted) {
      final eventDate =
          event.paymentDate.isBefore(cursorDate) ? cursorDate : event.paymentDate;
      if (remPrincipal > 0 && eventDate.isAfter(cursorDate)) {
        final accrued = InterestCalculator.calculate(
          principal: Money(remPrincipal),
          mode: interestMode,
          type: interestType,
          rateBps: interestRateBps,
          timeCalcMode: timeCalcMode,
          startDate: cursorDate,
          asOfDate: eventDate,
        ).interest.paise;
        remInterest += accrued;
        totalInterestAccrued += accrued;
      }

      final split = previewPaymentSplit(
        currentRemainingPrincipal: Money(remPrincipal),
        currentRemainingInterest: Money(remInterest),
        paymentAmount: event.amount,
        waiverAmount: event.waiver,
        allocationMode: event.allocationMode,
      );

      // Apply waiver
      int waiverLeft = split.waiverApplied.paise;
      final wI = waiverLeft < remInterest ? waiverLeft : remInterest;
      remInterest -= wI;
      waiverLeft -= wI;
      final wP = waiverLeft < remPrincipal ? waiverLeft : remPrincipal;
      remPrincipal -= wP;

      remPrincipal -= split.principalApplied.paise;
      remInterest -= split.interestApplied.paise;

      totalPrincipalPaid += split.principalApplied.paise;
      totalInterestPaid += split.interestApplied.paise;
      totalWaiver += split.waiverApplied.paise;
      cursorDate = eventDate;
    }

    // Accrue remaining interest from last event date up to asOfDate.
    if (remPrincipal > 0 && asOfDate.isAfter(cursorDate)) {
      final tailAccrued = InterestCalculator.calculate(
        principal: Money(remPrincipal),
        mode: interestMode,
        type: interestType,
        rateBps: interestRateBps,
        timeCalcMode: timeCalcMode,
        startDate: cursorDate,
        asOfDate: asOfDate,
      ).interest.paise;
      remInterest += tailAccrued;
      totalInterestAccrued += tailAccrued;
    }

    final int outstanding = remPrincipal + remInterest;
    final LoanAccountStatus status;
    if (outstanding <= 0) {
      status = LoanAccountStatus.paid;
    } else if (dueDate != null && _isDateAfterDay(asOfDate, dueDate)) {
      status = LoanAccountStatus.overdue;
    } else if (totalPrincipalPaid > 0 || totalInterestPaid > 0 || totalWaiver > 0) {
      status = LoanAccountStatus.partiallyPaid;
    } else {
      status = LoanAccountStatus.pending;
    }

    return LoanLedgerSummary(
      originalPrincipal: principal,
      remainingPrincipal: Money(remPrincipal < 0 ? 0 : remPrincipal),
      totalInterestAccrued: Money(totalInterestAccrued),
      totalInterestPaid: Money(totalInterestPaid),
      totalWaiver: Money(totalWaiver),
      totalPrincipalPaid: Money(totalPrincipalPaid),
      remainingInterest: Money(remInterest < 0 ? 0 : remInterest),
      status: status,
    );
  }

  static bool _isDateAfterDay(DateTime a, DateTime b) {
    final dayA = DateTime.utc(a.year, a.month, a.day);
    final dayB = DateTime.utc(b.year, b.month, b.day);
    return dayA.isAfter(dayB);
  }
}
