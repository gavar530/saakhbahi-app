import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:saakhbahi/core/database/app_database.dart';
import 'package:saakhbahi/core/money/loan_ledger_engine.dart';
import 'package:saakhbahi/core/money/money.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting();
  });

  tearDown(() async {
    await db.close();
  });

  test('records partial payment, updates loan status, and supports 30-day Recycle Bin', () async {
    final personId = await db.createPerson(
      PersonsCompanion.insert(
        name: 'सुरेश पटेल',
        phone: const Value('9988776655'),
      ),
    );

    final loanId = await db.createLoan(
      LoansCompanion.insert(
        personId: personId,
        direction: 'given',
        principalPaise: 1000000, // ₹10,000
        transactionDate: DateTime(2026, 1, 1),
        interestMode: const Value('rupees_per_100_per_month'),
        interestType: const Value('simple'),
        interestRateBps: const Value(200),
        timeCalcMode: const Value('full_months'),
        dueDate: Value(DateTime(2026, 12, 31)),
      ),
    );

    await db.recordPayment(
      loanId: loanId,
      amount: Money.fromRupees(2600),
      paymentDate: DateTime(2026, 4, 1),
      allocationMode: PaymentAllocationMode.interestFirst,
    );

    final loanAfter = await db.getLoanById(loanId);
    expect(loanAfter!.status, 'partially_paid');

    final payments = await db.getPaymentsForLoan(loanId);
    expect(payments.length, 1);
    expect(payments.first.interestAppliedPaise, 60000);
    expect(payments.first.principalAppliedPaise, 200000);

    // Soft-delete loan -> Recycle Bin -> Restore
    await db.softDeleteLoan(loanId);
    final activeLoans = await db.watchActiveLoans().first;
    expect(activeLoans, isEmpty);

    await db.restoreLoan(loanId);
    final restoredLoans = await db.watchActiveLoans().first;
    expect(restoredLoans.length, 1);
  });
}
