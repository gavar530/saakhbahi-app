import 'dart:io';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/money/money.dart';
import '../../features/dashboard/accounting_providers.dart';

/// Builds offline PDF Receipts and PDF Statements with optional UPI QR code
/// and the mandatory personal-accounting legal disclaimer.
class PdfReportService {
  static const String _disclaimerEn =
      'Disclaimer: This app is strictly for personal record-keeping and accounting. '
      'It does not provide legal advice and does not guarantee acceptance as binding legal proof.';

  /// Builds a standard NPCI UPI payment URI for optional QR code embedding.
  static String? buildUpiUri({
    required String? upiId,
    required String payeeName,
    required Money amount,
    String? note,
  }) {
    final cleanUpi = (upiId ?? '').trim();
    if (cleanUpi.isEmpty || !cleanUpi.contains('@')) return null;

    final rupees = (amount.paise / 100).toStringAsFixed(2);
    final params = <String, String>{
      'pa': cleanUpi,
      'pn': payeeName.trim().isEmpty ? 'SaakhBahi' : payeeName.trim(),
      if (amount.paise > 0) 'am': rupees,
      'cu': 'INR',
      if (note != null && note.trim().isNotEmpty) 'tn': note.trim(),
    };
    final query = params.entries
        .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
        .join('&');
    return 'upi://pay?$query';
  }

  /// Generates a clean A4 PDF receipt for a single loan entry.
  static Future<Uint8List> generateLoanReceiptPdf({
    required LoanWithSummary item,
    required String myName,
    String? upiId,
  }) async {
    final doc = pw.Document();
    final dateFmt = DateFormat('dd MMM yyyy');
    final upiUri = item.isGiven && item.summary.totalOutstanding.isPositive
        ? buildUpiUri(
            upiId: upiId,
            payeeName: myName,
            amount: item.summary.totalOutstanding,
            note: item.loan.reason ?? 'Account Settlement',
          )
        : null;

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'SaakhBahi — Account Receipt',
                        style: pw.TextStyle(
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        'Generated: ${dateFmt.format(DateTime.now())}',
                        style: const pw.TextStyle(
                          fontSize: 10,
                          color: PdfColors.grey700,
                        ),
                      ),
                    ],
                  ),
                  if (myName.trim().isNotEmpty)
                    pw.Text(
                      myName.trim(),
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                ],
              ),
              pw.Divider(height: 24),
              pw.Text(
                'Party: ${item.person?.name ?? "Account #${item.loan.personId}"}',
                style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
              ),
              if (item.person?.phone != null)
                pw.Text('Phone: ${item.person!.phone}'),
              pw.Text(
                'Type: ${item.isGiven ? "Money Given (To Receive)" : "Money Taken (To Give)"}',
              ),
              pw.Text('Date: ${dateFmt.format(item.loan.transactionDate)}'),
              if (item.loan.dueDate != null)
                pw.Text('Due Date: ${dateFmt.format(item.loan.dueDate!)}'),
              if (item.loan.reason != null)
                pw.Text('Reason: ${item.loan.reason}'),
              pw.SizedBox(height: 16),
              pw.TableHelper.fromTextArray(
                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                headerDecoration: const pw.BoxDecoration(
                  color: PdfColors.grey200,
                ),
                data: <List<String>>[
                  ['Metric', 'Amount (INR)'],
                  ['Original Principal', item.summary.originalPrincipal.formatInr()],
                  ['Total Interest Accrued', item.summary.totalInterestAccrued.formatInr()],
                  ['Total Paid', item.summary.totalPaid.formatInr()],
                  ['Discount / Waiver', item.summary.totalWaiver.formatInr()],
                  ['Remaining Principal', item.summary.remainingPrincipal.formatInr()],
                  ['Remaining Interest', item.summary.remainingInterest.formatInr()],
                  ['Total Outstanding', item.summary.totalOutstanding.formatInr()],
                ],
              ),
              if (upiUri != null) ...[
                pw.SizedBox(height: 20),
                pw.Row(
                  children: [
                    pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(),
                      data: upiUri,
                      width: 96,
                      height: 96,
                    ),
                    pw.SizedBox(width: 16),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'Optional UPI Payment QR',
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                        ),
                        pw.Text('UPI ID: $upiId'),
                        pw.Text(
                          'Amount: ${item.summary.totalOutstanding.formatInr()}',
                        ),
                      ],
                    ),
                  ],
                ),
              ],
              pw.Spacer(),
              pw.Divider(),
              pw.Text(
                _disclaimerEn,
                style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  /// Generates a multi-row A4 PDF Statement for a filtered set of loans.
  static Future<Uint8List> generateStatementPdf({
    required String title,
    required List<LoanWithSummary> items,
    required String myName,
  }) async {
    final doc = pw.Document();
    final dateFmt = DateFormat('dd/MM/yyyy');

    int totalReceive = 0;
    int totalGive = 0;
    for (final item in items) {
      final out = item.summary.totalOutstanding.paise;
      if (item.isGiven) {
        totalReceive += out;
      } else {
        totalGive += out;
      }
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          pw.Text(
            'SaakhBahi — $title',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(
            'Prepared by: ${myName.isEmpty ? "SaakhBahi User" : myName} • ${dateFmt.format(DateTime.now())}',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 12),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Total To Receive: ${Money(totalReceive).formatInr()}'),
              pw.Text('Total To Give: ${Money(totalGive).formatInr()}'),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
            ),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            data: <List<String>>[
              ['Date', 'Person', 'Direction', 'Principal', 'Interest', 'Paid', 'Balance', 'Status'],
              ...items.map((i) => [
                    dateFmt.format(i.loan.transactionDate),
                    i.person?.name ?? '#${i.loan.personId}',
                    i.isGiven ? 'Given' : 'Taken',
                    i.summary.originalPrincipal.formatInr(),
                    i.summary.totalInterestAccrued.formatInr(),
                    i.summary.totalPaid.formatInr(),
                    i.summary.totalOutstanding.formatInr(),
                    i.summary.status.dbValue,
                  ]),
            ],
          ),
          pw.SizedBox(height: 18),
          pw.Text(
            _disclaimerEn,
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
        ],
      ),
    );

    return doc.save();
  }

  /// Writes exported bytes to a temporary share file.
  static Future<File> writeTempExportFile({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final tmp = await getTemporaryDirectory();
    final file = File(p.join(tmp.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }
}
