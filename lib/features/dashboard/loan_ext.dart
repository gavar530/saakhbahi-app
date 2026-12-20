import 'accounting_providers.dart';

DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);

/// Shared derived values so PDF, CSV, calendar, reports and messages agree.
extension LoanViewX on LoanWithSummary {
  String get partyName => person?.name ?? '#${loan.personId}';

  bool get isSettled => !summary.totalOutstanding.isPositive;

  /// Days until due date (negative = already late). Null if no due date.
  int? get daysToDue {
    final d = loan.dueDate;
    if (d == null) return null;
    return _day(d).difference(_day(DateTime.now())).inDays;
  }

  bool get isOverdue => !isSettled && (daysToDue ?? 0) < 0;

  int get daysOverdue => isOverdue ? -(daysToDue!) : 0;

  String get statusLabel =>
      isSettled ? 'Settled' : (isOverdue ? 'Overdue' : 'Pending');
}
