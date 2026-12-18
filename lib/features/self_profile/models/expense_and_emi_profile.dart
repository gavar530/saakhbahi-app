import '../../../core/money/money.dart';

/// Represents one active EMI obligation.
class EmiEntry {
  final String id;
  final String name; // e.g., Home Loan, Bike EMI, Phone EMI
  final String? lenderName;
  final Money monthlyEmi;
  final int remainingMonths;
  final int dueDayOfMonth; // 1..31

  const EmiEntry({
    required this.id,
    required this.name,
    this.lenderName,
    required this.monthlyEmi,
    required this.remainingMonths,
    this.dueDayOfMonth = 5,
  });

  Money get remainingTotalObligation =>
      Money(monthlyEmi.paise * remainingMonths.clamp(0, 1200));

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'lenderName': lenderName,
        'monthlyEmiPaise': monthlyEmi.paise,
        'remainingMonths': remainingMonths,
        'dueDayOfMonth': dueDayOfMonth,
      };

  factory EmiEntry.fromJson(Map<String, dynamic> map) {
    return EmiEntry(
      id: map['id'] as String,
      name: map['name'] as String,
      lenderName: map['lenderName'] as String?,
      monthlyEmi: Money((map['monthlyEmiPaise'] as int?) ?? 0),
      remainingMonths: (map['remainingMonths'] as int?) ?? 0,
      dueDayOfMonth: (map['dueDayOfMonth'] as int?) ?? 5,
    );
  }
}

/// Independently upgradeable model for monthly expenses and running EMIs.
class ExpenseAndEmiProfile {
  final Money monthlyLivingExpenses;
  final List<EmiEntry> activeEmis;

  const ExpenseAndEmiProfile({
    this.monthlyLivingExpenses = Money.zero,
    this.activeEmis = const [],
  });

  int get activeEmiCount => activeEmis.length;

  Money get totalMonthlyEmi {
    int sum = 0;
    for (final emi in activeEmis) {
      sum += emi.monthlyEmi.paise;
    }
    return Money(sum);
  }

  Money get totalMonthlyOutflow => monthlyLivingExpenses + totalMonthlyEmi;

  ExpenseAndEmiProfile copyWith({
    Money? monthlyLivingExpenses,
    List<EmiEntry>? activeEmis,
  }) {
    return ExpenseAndEmiProfile(
      monthlyLivingExpenses:
          monthlyLivingExpenses ?? this.monthlyLivingExpenses,
      activeEmis: activeEmis ?? this.activeEmis,
    );
  }

  Map<String, dynamic> toJson() => {
        'monthlyLivingExpensesPaise': monthlyLivingExpenses.paise,
        'activeEmis': activeEmis.map((e) => e.toJson()).toList(),
      };

  factory ExpenseAndEmiProfile.fromJson(Map<String, dynamic> map) {
    final emis = (map['activeEmis'] as List? ?? const [])
        .map((e) => EmiEntry.fromJson(e as Map<String, dynamic>))
        .toList();
    return ExpenseAndEmiProfile(
      monthlyLivingExpenses:
          Money((map['monthlyLivingExpensesPaise'] as int?) ?? 0),
      activeEmis: emis,
    );
  }
}
