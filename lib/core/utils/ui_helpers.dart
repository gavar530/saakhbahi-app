import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Inline English/Hindi strings for text that is not in your ARB files yet.
///
/// Usage: `context.tr('Payment date', 'भुगतान की तारीख')`.
/// Any language other than Hindi falls back to the English text.
/// Later you can move these strings into your .arb files one by one.
extension InlineTr on BuildContext {
  bool get isHindi => Localizations.localeOf(this).languageCode == 'hi';

  String tr(String en, String hi) => isHindi ? hi : en;
}

/// Formats paise as an Indian-grouped rupee string, e.g. 12345000 -> ₹1,23,450.
String formatPaiseInr(int paise) {
  final negative = paise < 0;
  final abs = paise.abs();
  final fmt = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: abs % 100 == 0 ? 0 : 2,
  );
  return '${negative ? '-' : ''}${fmt.format(abs / 100)}';
}

/// Converts paise into text suitable for a rupee input field (no symbol).
String paiseToInputText(int paise) =>
    (paise / 100).toStringAsFixed(paise % 100 == 0 ? 0 : 2);

/// Whole calendar days from today to [date] (negative = in the past).
int daysFromToday(DateTime date) {
  final now = DateTime.now();
  final a = DateTime.utc(date.year, date.month, date.day);
  final b = DateTime.utc(now.year, now.month, now.day);
  return a.difference(b).inDays;
}
