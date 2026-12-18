import '../../../core/money/money.dart';
import 'career_and_business_profile.dart';
import 'expense_and_emi_profile.dart';
import 'income_profile.dart';
import 'self_profile_identity.dart';

/// Top-level versioned Self Profile aggregate uniting all 4 independently upgradeable modules.
class SelfProfileBundle {
  static const int currentVersion = 1;

  final int version;
  final SelfProfileIdentity identity;
  final IncomeProfile income;
  final ExpenseAndEmiProfile expensesAndEmis;
  final CareerAndBusinessProfile career;
  final DateTime updatedAt;

  const SelfProfileBundle({
    this.version = currentVersion,
    this.identity = const SelfProfileIdentity(),
    this.income = const IncomeProfile(),
    this.expensesAndEmis = const ExpenseAndEmiProfile(),
    this.career = const CareerAndBusinessProfile(),
    required this.updatedAt,
  });

  factory SelfProfileBundle.empty() => SelfProfileBundle(
        updatedAt: DateTime.now(),
      );

  /// Net monthly surplus/deficit = Total Income - (Living Expenses + Total EMIs).
  Money get netMonthlySavings =>
      income.totalMonthlyIncome - expensesAndEmis.totalMonthlyOutflow;

  /// EMI burden as percentage of total monthly income (0..100+).
  double get emiToIncomePercent {
    if (income.totalMonthlyIncome.paise <= 0) return 0;
    return (expensesAndEmis.totalMonthlyEmi.paise * 100.0) /
        income.totalMonthlyIncome.paise;
  }

  SelfProfileBundle copyWith({
    SelfProfileIdentity? identity,
    IncomeProfile? income,
    ExpenseAndEmiProfile? expensesAndEmis,
    CareerAndBusinessProfile? career,
    DateTime? updatedAt,
  }) {
    return SelfProfileBundle(
      version: version,
      identity: identity ?? this.identity,
      income: income ?? this.income,
      expensesAndEmis: expensesAndEmis ?? this.expensesAndEmis,
      career: career ?? this.career,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'identity': identity.toJson(),
        'income': income.toJson(),
        'expensesAndEmis': expensesAndEmis.toJson(),
        'career': career.toJson(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory SelfProfileBundle.fromJson(Map<String, dynamic> map) {
    return SelfProfileBundle(
      version: (map['version'] as int?) ?? 1,
      identity: SelfProfileIdentity.fromJson(
        (map['identity'] as Map<String, dynamic>?) ?? const {},
      ),
      income: IncomeProfile.fromJson(
        (map['income'] as Map<String, dynamic>?) ?? const {},
      ),
      expensesAndEmis: ExpenseAndEmiProfile.fromJson(
        (map['expensesAndEmis'] as Map<String, dynamic>?) ?? const {},
      ),
      career: CareerAndBusinessProfile.fromJson(
        (map['career'] as Map<String, dynamic>?) ?? const {},
      ),
      updatedAt: map['updatedAt'] != null
          ? DateTime.parse(map['updatedAt'] as String).toLocal()
          : DateTime.now(),
    );
  }
}
