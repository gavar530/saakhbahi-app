import 'package:flutter_test/flutter_test.dart';
import 'package:saakhbahi/core/money/money.dart';

void main() {
  group('Money integer paise arithmetic & Indian formatting', () {
    test('parses Indian formatted rupee strings accurately into integer paise', () {
      expect(Money.parseRupees('10000').paise, 1000000);
      expect(Money.parseRupees('₹1,25,500.50').paise, 12550050);
      expect(Money.parseRupees('500.5').paise, 50050);
    });

    test('formats rupees using Indian lakh/crore grouping', () {
      expect(Money.fromRupees(10000).formatInr(), '₹10,000');
      expect(const Money(12550050).formatInr(), '₹1,25,500.50');
      expect(Money.fromRupees(10000000).formatInr(), '₹1,00,00,000');
    });

    test('performs exact addition and subtraction with zero floating-point drift', () {
      final a = Money.parseRupees('0.10');
      final b = Money.parseRupees('0.20');
      expect((a + b).paise, 30);
      expect((a + b).formatInr(showZeroPaise: true), '₹0.30');
    });

    test('rejects negative or >2 decimal inputs by default', () {
      expect(() => Money.parseRupees('-100'), throwsFormatException);
      expect(() => Money.parseRupees('10.123'), throwsFormatException);
    });
  });
}
