import 'package:flutter_test/flutter_test.dart';
import 'package:saakhbahi/core/money/interest_calculator.dart';
import 'package:saakhbahi/core/money/loan_ledger_engine.dart';
import 'package:saakhbahi/core/money/money.dart';

void main() {
  group('LoanLedgerEngine — Partial Payments, Allocation & Waivers', () {
    test('Interest-first partial payment deducts interest before principal', () {
      final summary = LoanLedgerEngine.evaluate(
        principal: Money.fromRupees(10000),
        transactionDate: DateTime(2026, 1, 1),
        interestMode: InterestMode.rupeesPer100PerMonth,
        interestType: InterestType.simple,
        interestRateBps: 200, // ₹200/month
        timeCalcMode: TimeCalcMode.fullMonths,
        dueDate: DateTime(2026, 6, 1),
        payments: [
          LedgerPaymentEvent(
            paymentDate: DateTime(2026, 4, 1), // 3 months -> ₹600 interest
            amount: Money.fromRupees(2600),
            allocationMode: PaymentAllocationMode.interestFirst,
          ),
        ],
        asOfDate: DateTime(2026, 4, 1),
      );

      expect(summary.totalInterestPaid, Money.fromRupees(600));
      expect(summary.totalPrincipalPaid, Money.fromRupees(2000));
      expect(summary.remainingPrincipal, Money.fromRupees(8000));
      expect(summary.remainingInterest, Money.zero);
      expect(summary.status, LoanAccountStatus.partiallyPaid);
    });

    test('Principal-first partial payment reduces principal directly', () {
      final summary = LoanLedgerEngine.evaluate(
        principal: Money.fromRupees(10000),
        transactionDate: DateTime(2026, 1, 1),
        interestMode: InterestMode.rupeesPer100PerMonth,
        interestType: InterestType.simple,
        interestRateBps: 200,
        timeCalcMode: TimeCalcMode.fullMonths,
        dueDate: DateTime(2026, 6, 1),
        payments: [
          LedgerPaymentEvent(
            paymentDate: DateTime(2026, 4, 1), // ₹600 interest accrued
            amount: Money.fromRupees(2000),
            allocationMode: PaymentAllocationMode.principalFirst,
          ),
        ],
        asOfDate: DateTime(2026, 4, 1),
      );

      expect(summary.totalPrincipalPaid, Money.fromRupees(2000));
      expect(summary.remainingPrincipal, Money.fromRupees(8000));
      expect(summary.remainingInterest, Money.fromRupees(600));
      expect(summary.totalOutstanding, Money.fromRupees(8600));
    });

    test('Interest waiver closes loan as paid when principal is settled', () {
      final summary = LoanLedgerEngine.evaluate(
        principal: Money.fromRupees(10000),
        transactionDate: DateTime(2026, 1, 1),
        interestMode: InterestMode.rupeesPer100PerMonth,
        interestType: InterestType.simple,
        interestRateBps: 200,
        timeCalcMode: TimeCalcMode.fullMonths,
        dueDate: DateTime(2026, 4, 1),
        payments: [
          LedgerPaymentEvent(
            paymentDate: DateTime(2026, 4, 1),
            amount: Money.fromRupees(10000),
            waiver: Money.fromRupees(600), // Full interest waived
            allocationMode: PaymentAllocationMode.interestFirst,
          ),
        ],
        asOfDate: DateTime(2026, 4, 1),
      );

      expect(summary.totalWaiver, Money.fromRupees(600));
      expect(summary.totalOutstanding, Money.zero);
      expect(summary.status, LoanAccountStatus.paid);
    });

    test('Marks unpaid loan past dueDate as overdue', () {
      final summary = LoanLedgerEngine.evaluate(
        principal: Money.fromRupees(5000),
        transactionDate: DateTime(2026, 1, 1),
        interestMode: InterestMode.none,
        interestType: InterestType.simple,
        interestRateBps: 0,
        timeCalcMode: TimeCalcMode.days,
        dueDate: DateTime(2026, 2, 1),
        payments: const [],
        asOfDate: DateTime(2026, 2, 2),
      );

      expect(summary.status, LoanAccountStatus.overdue);
    });
  });
}
