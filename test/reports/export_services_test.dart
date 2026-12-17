import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:saakhbahi/core/money/money.dart';
import 'package:saakhbahi/services/pdf/csv_export_service.dart';
import 'package:saakhbahi/services/pdf/pdf_report_service.dart';

void main() {
  group('PDF & CSV Export Services', () {
    test('builds valid NPCI UPI QR payload when UPI ID is provided', () {
      final uri = PdfReportService.buildUpiUri(
        upiId: 'rajesh@upi',
        payeeName: 'Rajesh Sharma',
        amount: Money.fromRupees(10600),
        note: 'Shop Settlement',
      );
      expect(uri, isNotNull);
      expect(uri, startsWith('upi://pay?'));
      expect(uri, contains('pa=rajesh%40upi'));
      expect(uri, contains('am=10600.00'));
      expect(uri, contains('cu=INR'));
    });

    test('rejects invalid UPI ID without @ symbol', () {
      final uri = PdfReportService.buildUpiUri(
        upiId: 'invalid_upi',
        payeeName: 'Test',
        amount: Money.fromRupees(500),
      );
      expect(uri, isNull);
    });

    test('generates valid PDF statement header bytes', () async {
      final bytes = await PdfReportService.generateStatementPdf(
        title: 'Test Statement',
        items: const [],
        myName: 'Test User',
      );
      expect(bytes.length, greaterThan(100));
      expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
    });

    test('generates Excel-compatible UTF-8 BOM CSV bytes', () {
      final bytes = CsvExportService.buildLoansCsvBytes(const []);
      expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      final text = utf8.decode(bytes.sublist(3));
      expect(text, contains('Principal_INR'));
      expect(text, contains('Remaining_Balance_INR'));
    });
  });
}
