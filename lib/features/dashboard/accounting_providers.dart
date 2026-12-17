import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/money/interest_calculator.dart';
import '../../core/money/loan_ledger_engine.dart';
import '../../core/money/money.dart';
import '../../core/security/app_providers.dart';

class LoanWithSummary {
  final Loan loan;
  final Person? person;
  final List<Payment> payments;
  final LoanLedgerSummary summary;

  const LoanWithSummary({
    required this.loan,
    required this.person,
    required this.payments,
    required this.summary,
  });

  bool get isGiven => loan.direction == 'given';
}

class DashboardTotals {
  final Money totalToReceive;
  final Money totalToGive;
  final Money thisMonthInterest;
  final int overdueCount;
  final List<LoanWithSummary> overdueLoans;
  final List<LoanWithSummary> upcomingLoans;
  final List<LoanWithSummary> recentLoans;

  const DashboardTotals({
    required this.totalToReceive,
    required this.totalToGive,
    required this.thisMonthInterest,
    required this.overdueCount,
    required this.overdueLoans,
    required this.upcomingLoans,
    required this.recentLoans,
  });

  Money get netBalance => totalToReceive - totalToGive;

  static const DashboardTotals empty = DashboardTotals(
    totalToReceive: Money.zero,
    totalToGive: Money.zero,
    thisMonthInterest: Money.zero,
    overdueCount: 0,
    overdueLoans: [],
    upcomingLoans: [],
    recentLoans: [],
  );
}

final activePersonsProvider = StreamProvider<List<Person>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.watchActivePersons();
});

final activeLoansProvider = StreamProvider<List<Loan>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.watchActiveLoans();
});

final activePaymentsProvider = StreamProvider<List<Payment>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.watchActivePayments();
});

/// Combines active persons, loans, and payments into live ledger summaries.
final allLoanSummariesProvider = Provider<AsyncValue<List<LoanWithSummary>>>((ref) {
  final personsAsync = ref.watch(activePersonsProvider);
  final loansAsync = ref.watch(activeLoansProvider);
  final paymentsAsync = ref.watch(activePaymentsProvider);

  if (personsAsync.isLoading || loansAsync.isLoading || paymentsAsync.isLoading) {
    return const AsyncLoading();
  }
  if (personsAsync.hasError) {
    return AsyncError(personsAsync.error!, personsAsync.stackTrace!);
  }
  if (loansAsync.hasError) {
    return AsyncError(loansAsync.error!, loansAsync.stackTrace!);
  }
  if (paymentsAsync.hasError) {
    return AsyncError(paymentsAsync.error!, paymentsAsync.stackTrace!);
  }

  final personsById = {for (final p in personsAsync.value ?? <Person>[]) p.id: p};
  final paymentsByLoan = <int, List<Payment>>{};
  for (final pay in paymentsAsync.value ?? <Payment>[]) {
    paymentsByLoan.putIfAbsent(pay.loanId, () => []).add(pay);
  }

  final now = DateTime.now();
  final result = (loansAsync.value ?? <Loan>[]).map((loan) {
    final loanPayments = paymentsByLoan[loan.id] ?? const <Payment>[];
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
      asOfDate: now,
    );
    return LoanWithSummary(
      loan: loan,
      person: personsById[loan.personId],
      payments: loanPayments,
      summary: summary,
    );
  }).toList();

  return AsyncData(result);
});

final dashboardTotalsProvider = Provider<DashboardTotals>((ref) {
  final summaries = ref.watch(allLoanSummariesProvider).value;
  if (summaries == null || summaries.isEmpty) return DashboardTotals.empty;

  final now = DateTime.now();
  final monthStart = DateTime(now.year, now.month, 1);

  int receivePaise = 0;
  int givePaise = 0;
  int thisMonthInterestPaise = 0;
  final overdue = <LoanWithSummary>[];
  final upcoming = <LoanWithSummary>[];

  for (final item in summaries) {
    final out = item.summary.totalOutstanding.paise;
    if (out > 0) {
      if (item.isGiven) {
        receivePaise += out;
      } else {
        givePaise += out;
      }
      // Estimate this month's accrued interest for active principal
      final effectiveStart = item.loan.transactionDate.isAfter(monthStart)
          ? item.loan.transactionDate
          : monthStart;
      final monthlyInt = InterestCalculator.calculate(
        principal: item.summary.remainingPrincipal,
        mode: InterestMode.fromDb(item.loan.interestMode),
        type: InterestType.simple,
        rateBps: item.loan.interestRateBps,
        timeCalcMode: TimeCalcMode.days,
        startDate: effectiveStart,
        asOfDate: now,
      ).interest.paise;
      thisMonthInterestPaise += monthlyInt;
    }

    if (item.summary.status == LoanAccountStatus.overdue) {
      overdue.add(item);
    } else if (item.summary.status != LoanAccountStatus.paid &&
        item.loan.dueDate != null) {
      upcoming.add(item);
    }
  }

  upcoming.sort((a, b) => a.loan.dueDate!.compareTo(b.loan.dueDate!));

  return DashboardTotals(
    totalToReceive: Money(receivePaise),
    totalToGive: Money(givePaise),
    thisMonthInterest: Money(thisMonthInterestPaise),
    overdueCount: overdue.length,
    overdueLoans: overdue,
    upcomingLoans: upcoming.take(5).toList(),
    recentLoans: summaries.take(6).toList(),
  );
});
