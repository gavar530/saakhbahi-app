import 'money.dart';

/// How the interest rate is expressed for a loan entry.
enum InterestMode {
  none('none'),
  rupeesPer100PerMonth('rupees_per_100_per_month'),
  annualPercent('annual_percent');

  final String dbValue;
  const InterestMode(this.dbValue);

  static InterestMode fromDb(String value) {
    return InterestMode.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => InterestMode.none,
    );
  }
}

/// Simple vs Compound interest.
enum InterestType {
  simple('simple'),
  compound('compound');

  final String dbValue;
  const InterestType(this.dbValue);

  static InterestType fromDb(String value) {
    return InterestType.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => InterestType.simple,
    );
  }
}

/// Whether time is counted in exact days or completed calendar months.
enum TimeCalcMode {
  days('days'),
  fullMonths('full_months');

  final String dbValue;
  const TimeCalcMode(this.dbValue);

  static TimeCalcMode fromDb(String value) {
    return TimeCalcMode.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => TimeCalcMode.days,
    );
  }
}

class InterestCalculationResult {
  final Money principal;
  final Money interest;
  final int elapsedDays;
  final int completedMonths;

  const InterestCalculationResult({
    required this.principal,
    required this.interest,
    required this.elapsedDays,
    required this.completedMonths,
  });

  Money get totalPayable => principal + interest;
}

/// Pure, deterministic interest calculator using integer paise + BigInt arithmetic.
///
/// Rate representation:
/// - [rateBps] is in basis points (100 bps = 1% OR ₹1 per ₹100 per month).
///   Example: ₹2 per ₹100 per month -> rateBps = 200.
///   Example: 12.5% per annum -> rateBps = 1250.
class InterestCalculator {
  static final BigInt _bpsDenominator = BigInt.from(10000);
  static final BigInt _daysPerMonth = BigInt.from(30);
  static final BigInt _daysPerYear = BigInt.from(365);

  /// Calculates completed whole calendar months between [start] and [end].
  /// Strips time-of-day so timezone/DST shifts never affect accounting dates.
  static int completedCalendarMonths(DateTime start, DateTime end) {
    final s = DateTime.utc(start.year, start.month, start.day);
    final e = DateTime.utc(end.year, end.month, end.day);
    if (!e.isAfter(s)) return 0;

    int months = (e.year - s.year) * 12 + (e.month - s.month);
    if (e.day < s.day) {
      // Handle month-end anchor (e.g., Jan 31 -> Feb 28/29 counts as 1 full month).
      final lastDayOfEndMonth = DateTime.utc(e.year, e.month + 1, 0).day;
      if (e.day < lastDayOfEndMonth) {
        months -= 1;
      }
    }
    return months < 0 ? 0 : months;
  }

  /// Calculates exact elapsed calendar days between [start] and [end].
  static int elapsedCalendarDays(DateTime start, DateTime end) {
    final s = DateTime.utc(start.year, start.month, start.day);
    final e = DateTime.utc(end.year, end.month, end.day);
    final diff = e.difference(s).inDays;
    return diff < 0 ? 0 : diff;
  }

  /// Computes accrued interest from [startDate] to [asOfDate] on [principal].
  static InterestCalculationResult calculate({
    required Money principal,
    required InterestMode mode,
    required InterestType type,
    required int rateBps,
    required TimeCalcMode timeCalcMode,
    required DateTime startDate,
    required DateTime asOfDate,
  }) {
    final days = elapsedCalendarDays(startDate, asOfDate);
    final months = completedCalendarMonths(startDate, asOfDate);

    if (principal.paise <= 0 ||
        mode == InterestMode.none ||
        rateBps <= 0 ||
        days <= 0) {
      return InterestCalculationResult(
        principal: principal,
        interest: Money.zero,
        elapsedDays: days,
        completedMonths: months,
      );
    }

    final p = BigInt.from(principal.paise);
    final r = BigInt.from(rateBps);
    final BigInt interestPaise;

    if (type == InterestType.simple) {
      interestPaise = _calculateSimple(
        principal: p,
        rateBps: r,
        mode: mode,
        timeCalcMode: timeCalcMode,
        days: days,
        months: months,
      );
    } else {
      interestPaise = _calculateCompound(
        principal: p,
        rateBps: r,
        mode: mode,
        timeCalcMode: timeCalcMode,
        days: days,
        months: months,
      );
    }

    return InterestCalculationResult(
      principal: principal,
      interest: Money(interestPaise.toInt()),
      elapsedDays: days,
      completedMonths: months,
    );
  }

  static BigInt _calculateSimple({
    required BigInt principal,
    required BigInt rateBps,
    required InterestMode mode,
    required TimeCalcMode timeCalcMode,
    required int days,
    required int months,
  }) {
    if (mode == InterestMode.rupeesPer100PerMonth) {
      if (timeCalcMode == TimeCalcMode.fullMonths) {
        // P * (rateBps / 10000) * months
        return _divRoundHalfUp(
          principal * rateBps * BigInt.from(months),
          _bpsDenominator,
        );
      } else {
        // P * (rateBps / 10000) * (days / 30)
        return _divRoundHalfUp(
          principal * rateBps * BigInt.from(days),
          _bpsDenominator * _daysPerMonth,
        );
      }
    } else {
      // Annual percent
      if (timeCalcMode == TimeCalcMode.fullMonths) {
        // P * (rateBps / 10000) * (months / 12)
        return _divRoundHalfUp(
          principal * rateBps * BigInt.from(months),
          _bpsDenominator * BigInt.from(12),
        );
      } else {
        // P * (rateBps / 10000) * (days / 365)
        return _divRoundHalfUp(
          principal * rateBps * BigInt.from(days),
          _bpsDenominator * _daysPerYear,
        );
      }
    }
  }

  /// Compound interest computed in fixed-point scaled BigInt (10^12 precision)
  /// to guarantee zero floating-point drift across arbitrary periods.
  static BigInt _calculateCompound({
    required BigInt principal,
    required BigInt rateBps,
    required InterestMode mode,
    required TimeCalcMode timeCalcMode,
    required int days,
    required int months,
  }) {
    final scale = BigInt.from(1000000000000); // 10^12
    BigInt amountScaled = principal * scale;

    if (mode == InterestMode.rupeesPer100PerMonth) {
      // Monthly compounding: factor per full month = (10000 + rateBps) / 10000
      final int wholeMonths =
          timeCalcMode == TimeCalcMode.fullMonths ? months : days ~/ 30;
      final int remDays =
          timeCalcMode == TimeCalcMode.fullMonths ? 0 : days % 30;

      for (int i = 0; i < wholeMonths; i++) {
        amountScaled =
            (amountScaled * (_bpsDenominator + rateBps)) ~/ _bpsDenominator;
      }
      if (remDays > 0) {
        // Simple pro-rata for remaining fractional days within the partial month
        final partialInterestScaled =
            (amountScaled * rateBps * BigInt.from(remDays)) ~/
                (_bpsDenominator * _daysPerMonth);
        amountScaled += partialInterestScaled;
      }
    } else {
      // Annual compounding: factor per full year = (10000 + rateBps) / 10000
      if (timeCalcMode == TimeCalcMode.fullMonths) {
        final int wholeYears = months ~/ 12;
        final int remMonths = months % 12;
        for (int i = 0; i < wholeYears; i++) {
          amountScaled =
              (amountScaled * (_bpsDenominator + rateBps)) ~/ _bpsDenominator;
        }
        if (remMonths > 0) {
          final partialInterestScaled =
              (amountScaled * rateBps * BigInt.from(remMonths)) ~/
                  (_bpsDenominator * BigInt.from(12));
          amountScaled += partialInterestScaled;
        }
      } else {
        final int wholeYears = days ~/ 365;
        final int remDays = days % 365;
        for (int i = 0; i < wholeYears; i++) {
          amountScaled =
              (amountScaled * (_bpsDenominator + rateBps)) ~/ _bpsDenominator;
        }
        if (remDays > 0) {
          final partialInterestScaled =
              (amountScaled * rateBps * BigInt.from(remDays)) ~/
                  (_bpsDenominator * _daysPerYear);
          amountScaled += partialInterestScaled;
        }
      }
    }

    final finalAmount = _divRoundHalfUp(amountScaled, scale);
    final interest = finalAmount - principal;
    return interest < BigInt.zero ? BigInt.zero : interest;
  }

  /// Half-up integer division for BigInt: rounds .5 upward to nearest paise.
  static BigInt _divRoundHalfUp(BigInt numerator, BigInt denominator) {
    if (numerator <= BigInt.zero) return BigInt.zero;
    return (numerator + (denominator ~/ BigInt.two)) ~/ denominator;
  }
}
