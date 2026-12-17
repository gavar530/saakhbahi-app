import 'package:flutter_test/flutter_test.dart';
import 'package:saakhbahi/core/money/interest_calculator.dart';
import 'package:saakhbahi/core/money/money.dart';

void main() {
  group('InterestCalculator — Mandatory & Edge-Case Verification', () {
    test('MANDATORY EXAMPLE: ₹10,000 @ ₹2/₹100/month for 3 months Simple = ₹600', () {
      final result = InterestCalculator.calculate(
        principal: Money.fromRupees(10000),
        mode: InterestMode.rupeesPer100PerMonth,
        type: InterestType.simple,
        rateBps: 200, // ₹2 per ₹100 per month
        timeCalcMode: TimeCalcMode.fullMonths,
        startDate: DateTime(2026, 1, 1),
        asOfDate: DateTime(2026, 4, 1),
      );

      expect(result.completedMonths, 3);
      expect(result.interest, Money.fromRupees(600));
      expect(result.totalPayable, Money.fromRupees(10600));
    });

    test('No interest mode always returns ₹0', () {
      final result = InterestCalculator.calculate(
        principal: Money.fromRupees(50000),
        mode: InterestMode.none,
        type: InterestType.simple,
        rateBps: 200,
        timeCalcMode: TimeCalcMode.days,
        startDate: DateTime(2026, 1, 1),
        asOfDate: DateTime(2026, 12, 31),
      );
      expect(result.interest, Money.zero);
    });

    test('Simple interest by exact days (₹10,000 @ ₹2/₹100/month for 15 days = ₹100)', () {
      final result = InterestCalculator.calculate(
        principal: Money.fromRupees(10000),
        mode: InterestMode.rupeesPer100PerMonth,
        type: InterestType.simple,
        rateBps: 200,
        timeCalcMode: TimeCalcMode.days,
        startDate: DateTime(2026, 3, 1),
        asOfDate: DateTime(2026, 3, 16),
      );
      expect(result.elapsedDays, 15);
      expect(result.interest, Money.fromRupees(100));
    });

    test('Annual percent simple interest (₹10,000 @ 12% p.a. for 6 full months = ₹600)', () {
      final result = InterestCalculator.calculate(
        principal: Money.fromRupees(10000),
        mode: InterestMode.annualPercent,
        type: InterestType.simple,
        rateBps: 1200,
        timeCalcMode: TimeCalcMode.fullMonths,
        startDate: DateTime(2026, 1, 1),
        asOfDate: DateTime(2026, 7, 1),
      );
      expect(result.completedMonths, 6);
      expect(result.interest, Money.fromRupees(600));
    });

    test('Compound interest monthly (₹10,000 @ ₹2/₹100/month for 2 full months = ₹404)', () {
      // Month 1: 10000 * 1.02 = 10200
      // Month 2: 10200 * 1.02 = 10404 -> Interest = ₹404
      final result = InterestCalculator.calculate(
        principal: Money.fromRupees(10000),
        mode: InterestMode.rupeesPer100PerMonth,
        type: InterestType.compound,
        rateBps: 200,
        timeCalcMode: TimeCalcMode.fullMonths,
        startDate: DateTime(2026, 1, 1),
        asOfDate: DateTime(2026, 3, 1),
      );
      expect(result.interest, Money.fromRupees(404));
    });

    test('Compound interest annual (₹10,000 @ 10% p.a. for 2 full years = ₹2,100)', () {
      final result = InterestCalculator.calculate(
        principal: Money.fromRupees(10000),
        mode: InterestMode.annualPercent,
        type: InterestType.compound,
        rateBps: 1000,
        timeCalcMode: TimeCalcMode.fullMonths,
        startDate: DateTime(2024, 1, 1),
        asOfDate: DateTime(2026, 1, 1),
      );
      expect(result.interest, Money.fromRupees(2100));
    });
  });
}
