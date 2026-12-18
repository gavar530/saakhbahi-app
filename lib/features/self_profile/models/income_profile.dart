import '../../../core/money/money.dart';

/// Represents a single earning stream (e.g. Salary, Rent, Business, Freelance).
class IncomeSourceItem {
  final String id;
  final String title;
  final String category; // 'salary', 'business', 'rent', 'agriculture', 'other'
  final Money monthlyAmount;

  const IncomeSourceItem({
    required this.id,
    required this.title,
    required this.category,
    required this.monthlyAmount,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'monthlyAmountPaise': monthlyAmount.paise,
      };

  factory IncomeSourceItem.fromJson(Map<String, dynamic> map) {
    return IncomeSourceItem(
      id: map['id'] as String,
      title: map['title'] as String,
      category: (map['category'] as String?) ?? 'other',
      monthlyAmount: Money((map['monthlyAmountPaise'] as int?) ?? 0),
    );
  }
}

/// Independently upgradeable model for monthly salary & multi-source earnings.
class IncomeProfile {
  final Money monthlySalary;
  final List<IncomeSourceItem> additionalSources;

  const IncomeProfile({
    this.monthlySalary = Money.zero,
    this.additionalSources = const [],
  });

  int get totalEarningSourcesCount =>
      (monthlySalary.isPositive ? 1 : 0) + additionalSources.length;

  Money get totalMonthlyIncome {
    int total = monthlySalary.paise;
    for (final src in additionalSources) {
      total += src.monthlyAmount.paise;
    }
    return Money(total);
  }

  IncomeProfile copyWith({
    Money? monthlySalary,
    List<IncomeSourceItem>? additionalSources,
  }) {
    return IncomeProfile(
      monthlySalary: monthlySalary ?? this.monthlySalary,
      additionalSources: additionalSources ?? this.additionalSources,
    );
  }

  Map<String, dynamic> toJson() => {
        'monthlySalaryPaise': monthlySalary.paise,
        'additionalSources': additionalSources.map((e) => e.toJson()).toList(),
      };

  factory IncomeProfile.fromJson(Map<String, dynamic> map) {
    final list = (map['additionalSources'] as List? ?? const [])
        .map((e) => IncomeSourceItem.fromJson(e as Map<String, dynamic>))
        .toList();
    return IncomeProfile(
      monthlySalary: Money((map['monthlySalaryPaise'] as int?) ?? 0),
      additionalSources: list,
    );
  }
}
