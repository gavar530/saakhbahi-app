/// Immutable monetary value stored strictly in integer paise (1 INR = 100 paise).
/// Never uses IEEE-754 floating-point math for accounting calculations.
class Money implements Comparable<Money> {
  final int paise;

  const Money(this.paise);

  static const Money zero = Money(0);

  factory Money.fromRupees(int rupees) => Money(rupees * 100);

  /// Parses user-entered rupee strings like "10000", "1,25,500.50", or "₹500.5".
  /// Throws [FormatException] for invalid or negative inputs when [allowNegative] is false.
  factory Money.parseRupees(String input, {bool allowNegative = false}) {
    final cleaned = input
        .trim()
        .replaceAll('₹', '')
        .replaceAll(',', '')
        .replaceAll(' ', '');
    if (cleaned.isEmpty) {
      throw const FormatException('Amount cannot be empty');
    }

    final negative = cleaned.startsWith('-');
    if (negative && !allowNegative) {
      throw const FormatException('Negative amount is not allowed');
    }
    final unsigned = negative ? cleaned.substring(1) : cleaned;
    final parts = unsigned.split('.');
    if (parts.length > 2) {
      throw FormatException('Invalid amount format: $input');
    }

    final rupeePart = parts[0].isEmpty ? 0 : int.parse(parts[0]);
    int paisePart = 0;
    if (parts.length == 2 && parts[1].isNotEmpty) {
      final frac = parts[1];
      if (frac.length > 2) {
        throw FormatException('Maximum 2 decimal places allowed: $input');
      }
      paisePart = frac.length == 1 ? int.parse(frac) * 10 : int.parse(frac);
    }

    final total = rupeePart * 100 + paisePart;
    return Money(negative ? -total : total);
  }

  Money operator +(Money other) => Money(paise + other.paise);
  Money operator -(Money other) => Money(paise - other.paise);
  Money operator -() => Money(-paise);

  bool get isZero => paise == 0;
  bool get isNegative => paise < 0;
  bool get isPositive => paise > 0;

  /// Formats using the Indian numbering system (e.g., ₹1,25,500 or ₹1,25,500.50).
  String formatInr({bool showZeroPaise = false}) {
    final sign = paise < 0 ? '-' : '';
    final absPaise = paise.abs();
    final rupees = absPaise ~/ 100;
    final remPaise = absPaise % 100;

    final grouped = _formatIndianInteger(rupees);
    if (remPaise == 0 && !showZeroPaise) {
      return '$sign₹$grouped';
    }
    final paiseStr = remPaise.toString().padLeft(2, '0');
    return '$sign₹$grouped.$paiseStr';
  }

  static String _formatIndianInteger(int value) {
    final s = value.toString();
    if (s.length <= 3) return s;
    final lastThree = s.substring(s.length - 3);
    final rest = s.substring(0, s.length - 3);
    final buffer = StringBuffer();
    for (int i = 0; i < rest.length; i++) {
      buffer.write(rest[i]);
      final remaining = rest.length - i - 1;
      if (remaining > 0 && remaining % 2 == 0) {
        buffer.write(',');
      }
    }
    return '$buffer,$lastThree';
  }

  @override
  int compareTo(Money other) => paise.compareTo(other.paise);

  @override
  bool operator ==(Object other) => other is Money && other.paise == paise;

  @override
  int get hashCode => paise.hashCode;

  @override
  String toString() => formatInr(showZeroPaise: true);
}
