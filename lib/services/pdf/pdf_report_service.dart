import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/money/money.dart';
import '../../features/dashboard/accounting_providers.dart';
import '../../features/dashboard/loan_ext.dart';

/// Fonts + logo, loaded once. Falls back to built-in fonts if assets are missing.
class _Ctx {
  final pw.ThemeData theme;
  final bool unicode;
  final Uint8List? logo;
  const _Ctx(this.theme, this.unicode, this.logo);

  String s(String t) => unicode ? t : t.replaceAll('₹', 'Rs.');
  String inr(Money m) => s(m.formatInr());
  String u(String both, String en) => unicode ? both : en;
}

class _Party {
  final String name;
  final String? phone;
  int n = 0, rec = 0, give = 0;
  _Party(this.name, this.phone);
}

/// Builds offline PDF Receipts and Statements with logo, optional UPI QR,
/// Hindi (Devanagari) support and the personal-accounting disclaimer.
class PdfReportService {
  static const _brand = PdfColor.fromInt(0xFF0E9AA7);
  static const _green = PdfColor.fromInt(0xFF1B8A4B);
  static const _orange = PdfColor.fromInt(0xFFE07B00);
  static const _red = PdfColor.fromInt(0xFFC62828);

  static const String _disclaimerEn =
      'Disclaimer: This app is strictly for personal record-keeping and accounting. '
      'It does not provide legal advice and does not guarantee acceptance as binding legal proof.';

  static _Ctx? _cache;

  static Future<_Ctx> _ctx() async {
    if (_cache != null) return _cache!;
    pw.ThemeData theme;
    var unicode = true;
    try {
      Future<pw.Font> f(String n) async =>
          pw.Font.ttf(await rootBundle.load('assets/fonts/$n'));
      theme = pw.ThemeData.withFont(
        base: await f('NotoSans-Regular.ttf'),
        bold: await f('NotoSans-Bold.ttf'),
        fontFallback: [
          await f('NotoSansDevanagari-Regular.ttf'),
          await f('NotoSansDevanagari-Bold.ttf'),
        ],
      );
    } catch (_) {
      theme = pw.ThemeData.base();
      unicode = false;
    }
    Uint8List? logo;
    try {
      logo = (await rootBundle.load('assets/images/app_logo.png'))
          .buffer
          .asUint8List();
    } catch (_) {}
    return _cache = _Ctx(theme, unicode, logo);
  }

  /// Standard NPCI UPI payment URI for QR embedding.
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

  // ───────────────────────── shared widgets ─────────────────────────

  static pw.Widget _logo(_Ctx c, {double size = 40}) {
    final mark = c.logo != null
        ? pw.SizedBox(
            width: size,
            height: size,
            child: pw.Image(pw.MemoryImage(c.logo!), fit: pw.BoxFit.contain),
          )
        : pw.Container(
            width: size,
            height: size,
            alignment: pw.Alignment.center,
            decoration:
                const pw.BoxDecoration(color: _brand, shape: pw.BoxShape.circle),
            child: pw.Text(
              'SB',
              style: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
                fontSize: size * 0.38,
              ),
            ),
          );
    return pw.Row(children: [
      mark,
      pw.SizedBox(width: 8),
      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(
          'SaakhBahi',
          style: pw.TextStyle(
            color: _brand,
            fontWeight: pw.FontWeight.bold,
            fontSize: 18,
          ),
        ),
        pw.Text(
          c.u('Smart Personal Ledger • साख बही', 'Smart Personal Ledger'),
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
        ),
      ]),
    ]);
  }

  static pw.Widget _header(_Ctx c, String title, String sub) => pw.Column(
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _logo(c),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(title,
                      style: pw.TextStyle(
                          fontSize: 13, fontWeight: pw.FontWeight.bold)),
                  pw.Text(sub,
                      style: const pw.TextStyle(
                          fontSize: 8.5, color: PdfColors.grey700)),
                ],
              ),
            ],
          ),
          pw.Divider(color: _brand, thickness: 1.5, height: 14),
        ],
      );

  static pw.Widget _footer(pw.Context x) => pw.Column(children: [
        pw.Divider(color: PdfColors.grey400, height: 10),
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(
            child: pw.Text(_disclaimerEn,
                style:
                    const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
          ),
          pw.SizedBox(width: 12),
          pw.Text('Page ${x.pageNumber}/${x.pagesCount}',
              style: const pw.TextStyle(fontSize: 8)),
        ]),
      ]);

  static pw.Widget _box(String label, String value, PdfColor color) =>
      pw.Expanded(
        child: pw.Container(
          margin: const pw.EdgeInsets.only(right: 6),
          padding: const pw.EdgeInsets.all(7),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: color, width: 0.8),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(label,
                  style:
                      const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
              pw.SizedBox(height: 3),
              pw.Text(value,
                  style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                      color: color)),
            ],
          ),
        ),
      );

  static pw.Widget _card(String title, List<String> lines) => pw.Expanded(
        child: pw.Container(
          margin: const pw.EdgeInsets.only(right: 8),
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey400, width: 0.6),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(title,
                  style: pw.TextStyle(
                      fontSize: 7.5,
                      color: _brand,
                      fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 3),
              ...lines.map((l) => pw.Text(l, style: const pw.TextStyle(fontSize: 10))),
            ],
          ),
        ),
      );

  static pw.Widget _kv(String k, String v) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 3),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.SizedBox(
            width: 95,
            child: pw.Text(k,
                style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700)),
          ),
          pw.Expanded(child: pw.Text(v, style: const pw.TextStyle(fontSize: 10))),
        ]),
      );

  static pw.Widget _sign(String t) => pw.Column(children: [
        pw.Container(width: 150, height: 0.8, color: PdfColors.grey800),
        pw.SizedBox(height: 4),
        pw.Text(t, style: const pw.TextStyle(fontSize: 8)),
      ]);

  static pw.Widget _qr(String uri, String upiId, String amount) => pw.Row(
        children: [
          pw.BarcodeWidget(
            barcode: pw.Barcode.qrCode(),
            data: uri,
            width: 90,
            height: 90,
          ),
          pw.SizedBox(width: 14),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('Scan to pay via any UPI app',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.Text('UPI ID: $upiId'),
            pw.Text('Amount: $amount'),
          ]),
        ],
      );

  // ───────────────────────── receipt ─────────────────────────

  /// Detailed A4 receipt for a single loan entry.
  static Future<Uint8List> generateLoanReceiptPdf({
    required LoanWithSummary item,
    required String myName,
    String? upiId,
  }) async {
    final c = await _ctx();
    final doc = pw.Document(
        title: 'SaakhBahi Receipt', author: 'SaakhBahi', creator: 'SaakhBahi');
    final df = DateFormat('dd MMM yyyy');
    final sm = item.summary;
    final out = sm.totalOutstanding;
    final now = DateTime.now();
    final receiptNo = 'SB-${item.loan.id}-${DateFormat('yyMMdd').format(now)}';
    final statusColor =
        item.isSettled ? _green : (item.isOverdue ? _red : _orange);

    final upiUri = item.isGiven && out.isPositive
        ? buildUpiUri(
            upiId: upiId,
            payeeName: myName,
            amount: out,
            note: item.loan.reason ?? 'Account Settlement',
          )
        : null;

    final due = item.loan.dueDate;
    var dueNote = '';
    if (due != null && !item.isSettled) {
      final d = item.daysToDue ?? 0;
      dueNote = item.isOverdue
          ? '  (${item.daysOverdue} days overdue)'
          : (d == 0 ? '  (due today)' : '  ($d days left)');
    }

    final totalDue = sm.originalPrincipal.paise + sm.totalInterestAccrued.paise;
    final cleared = sm.totalPaid.paise + sm.totalWaiver.paise;
    final pct = totalDue <= 0 ? 0 : (cleared * 100 / totalDue).clamp(0, 100).round();
    final partyName = c.s(item.partyName);

    doc.addPage(
      pw.MultiPage(
        theme: c.theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 24, 28, 24),
        header: (_) => _header(
          c,
          c.u('ACCOUNT RECEIPT • खाता रसीद', 'ACCOUNT RECEIPT'),
          'No: $receiptNo  •  ${df.format(now)}',
        ),
        footer: _footer,
        build: (_) => [
          pw.Row(children: [
            pw.Container(
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: pw.BoxDecoration(
                color: statusColor,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(10)),
              ),
              child: pw.Text(
                item.statusLabel.toUpperCase(),
                style: pw.TextStyle(
                    color: PdfColors.white,
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 9),
              ),
            ),
            pw.SizedBox(width: 8),
            pw.Text(
              item.isGiven ? 'Money Given (To Receive)' : 'Money Taken (To Give)',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
          ]),
          pw.SizedBox(height: 10),
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            _card('PARTY', [
              partyName,
              if ((item.person?.phone ?? '').isNotEmpty) 'Phone: ${item.person!.phone}',
              if ((item.person?.email ?? '').isNotEmpty) 'Email: ${item.person!.email}',
            ]),
            _card('PREPARED BY', [
              myName.trim().isEmpty ? 'SaakhBahi User' : c.s(myName.trim()),
              'Generated: ${DateFormat('dd MMM yyyy, hh:mm a').format(now)}',
            ]),
          ]),
          pw.SizedBox(height: 12),
          _kv('Entry Date', df.format(item.loan.transactionDate)),
          if (due != null) _kv('Due Date', '${df.format(due)}$dueNote'),
          if ((item.loan.reason ?? '').trim().isNotEmpty)
            _kv('Reason', c.s(item.loan.reason!.trim())),
          _kv('Entry ID', '#${item.loan.id}'),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: _brand),
            oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
            cellAlignments: {1: pw.Alignment.centerRight},
            headerAlignments: {1: pw.Alignment.centerRight},
            cellPadding:
                const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            data: <List<String>>[
              ['Description', 'Amount (INR)'],
              ['Original Principal', c.inr(sm.originalPrincipal)],
              ['Total Interest Accrued', c.inr(sm.totalInterestAccrued)],
              ['Total Paid', c.inr(sm.totalPaid)],
              ['Discount / Waiver', c.inr(sm.totalWaiver)],
              ['Remaining Principal', c.inr(sm.remainingPrincipal)],
              ['Remaining Interest', c.inr(sm.remainingInterest)],
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              border: pw.Border.all(color: statusColor, width: 1),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('TOTAL OUTSTANDING',
                    style: pw.TextStyle(
                        fontSize: 12, fontWeight: pw.FontWeight.bold)),
                pw.Text(c.inr(out),
                    style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: statusColor)),
              ],
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Text('Cleared: $pct%', style: const pw.TextStyle(fontSize: 8.5)),
          pw.SizedBox(height: 3),
          pw.Row(children: [
            if (pct > 0)
              pw.Expanded(
                  flex: pct, child: pw.Container(height: 8, color: _green)),
            if (pct < 100)
              pw.Expanded(
                  flex: 100 - pct,
                  child: pw.Container(height: 8, color: PdfColors.grey300)),
          ]),
          if (upiUri != null) ...[
            pw.SizedBox(height: 16),
            _qr(upiUri, upiId!.trim(), c.inr(out)),
          ],
          pw.SizedBox(height: 34),
          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            _sign('Prepared by: ${myName.trim().isEmpty ? "SaakhBahi User" : c.s(myName.trim())}'),
            _sign('Party: $partyName'),
          ]),
        ],
      ),
    );
    return doc.save();
  }

  // ───────────────────────── statement ─────────────────────────

  /// Landscape statement: summary, party-wise totals and full entry table.
  static Future<Uint8List> generateStatementPdf({
    required String title,
    required List<LoanWithSummary> items,
    required String myName,
    String? upiId,
    String? filterNote,
  }) async {
    final c = await _ctx();
    final doc = pw.Document(
        title: 'SaakhBahi $title', author: 'SaakhBahi', creator: 'SaakhBahi');
    final df = DateFormat('dd/MM/yyyy');
    final sorted = [...items]
      ..sort((a, b) => a.loan.transactionDate.compareTo(b.loan.transactionDate));

    int rec = 0, give = 0, prin = 0, intr = 0, paid = 0, waiv = 0, overdue = 0;
    final parties = <int, _Party>{};
    for (final i in sorted) {
      final s = i.summary;
      final out = s.totalOutstanding.paise;
      prin += s.originalPrincipal.paise;
      intr += s.totalInterestAccrued.paise;
      paid += s.totalPaid.paise;
      waiv += s.totalWaiver.paise;
      final pt = parties.putIfAbsent(
          i.loan.personId, () => _Party(c.s(i.partyName), i.person?.phone));
      pt.n++;
      if (i.isGiven) {
        rec += out;
        pt.rec += out;
      } else {
        give += out;
        pt.give += out;
      }
      if (i.isOverdue) overdue++;
    }
    final net = rec - give;
    String m(int paise) => c.inr(Money(paise));

    final upiUri = parties.length == 1 && net > 0
        ? buildUpiUri(
            upiId: upiId,
            payeeName: myName,
            amount: Money(net),
            note: 'Account Settlement')
        : null;

    doc.addPage(
      pw.MultiPage(
        theme: c.theme,
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.fromLTRB(24, 20, 24, 20),
        header: (_) => _header(
          c,
          c.s(title).toUpperCase(),
          'Prepared by: ${myName.trim().isEmpty ? "SaakhBahi User" : c.s(myName.trim())}  •  ${DateFormat('dd/MM/yyyy hh:mm a').format(DateTime.now())}',
        ),
        footer: _footer,
        build: (_) => [
          if ((filterNote ?? '').isNotEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Text('Filters: ${c.s(filterNote!)}',
                  style: const pw.TextStyle(
                      fontSize: 9, color: PdfColors.grey700)),
            ),
          pw.Row(children: [
            _box('TO RECEIVE', m(rec), _green),
            _box('TO GIVE', m(give), _orange),
            _box('NET POSITION', m(net), net >= 0 ? _green : _red),
            _box('INTEREST ACCRUED', m(intr), _brand),
            _box('TOTAL PAID', m(paid), PdfColors.blueGrey700),
            _box('ENTRIES / OVERDUE', '${items.length} / $overdue',
                overdue > 0 ? _red : PdfColors.grey800),
          ]),
          if (parties.length > 1) ...[
            pw.SizedBox(height: 12),
            pw.Text('Party-wise Summary',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 4),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 8.5,
                  color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: _brand),
              oddRowDecoration:
                  const pw.BoxDecoration(color: PdfColors.grey100),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              cellAlignments: {
                2: pw.Alignment.centerRight,
                3: pw.Alignment.centerRight,
                4: pw.Alignment.centerRight,
                5: pw.Alignment.centerRight,
              },
              data: <List<String>>[
                ['Party', 'Phone', 'Entries', 'To Receive', 'To Give', 'Net'],
                ...(parties.values.toList()
                      ..sort((a, b) =>
                          (b.rec - b.give).abs().compareTo((a.rec - a.give).abs())))
                    .map((x) => [
                          x.name,
                          x.phone ?? '-',
                          '${x.n}',
                          m(x.rec),
                          m(x.give),
                          m(x.rec - x.give),
                        ]),
              ],
            ),
          ],
          pw.SizedBox(height: 12),
          pw.Text('Detailed Entries',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 8,
                color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: _brand),
            oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
            cellStyle: const pw.TextStyle(fontSize: 7.5),
            cellPadding:
                const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            cellAlignments: {
              0: pw.Alignment.center,
              5: pw.Alignment.centerRight,
              6: pw.Alignment.centerRight,
              7: pw.Alignment.centerRight,
              8: pw.Alignment.centerRight,
              9: pw.Alignment.centerRight,
            },
            data: <List<String>>[
              ['#', 'Date', 'Party', 'Type', 'Reason', 'Principal', 'Interest',
                'Paid', 'Waiver', 'Balance', 'Due', 'Status'],
              for (var k = 0; k < sorted.length; k++)
                [
                  '${k + 1}',
                  df.format(sorted[k].loan.transactionDate),
                  c.s(sorted[k].partyName),
                  sorted[k].isGiven ? 'Given' : 'Taken',
                  c.s(sorted[k].loan.reason ?? '-'),
                  c.inr(sorted[k].summary.originalPrincipal),
                  c.inr(sorted[k].summary.totalInterestAccrued),
                  c.inr(sorted[k].summary.totalPaid),
                  c.inr(sorted[k].summary.totalWaiver),
                  c.inr(sorted[k].summary.totalOutstanding),
                  sorted[k].loan.dueDate != null
                      ? df.format(sorted[k].loan.dueDate!)
                      : '-',
                  sorted[k].isOverdue
                      ? 'Overdue (${sorted[k].daysOverdue}d)'
                      : sorted[k].statusLabel,
                ],
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'TOTAL  •  Principal ${m(prin)}  •  Interest ${m(intr)}  •  Paid ${m(paid)}  •  Waiver ${m(waiv)}',
            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),
          if (upiUri != null) ...[
            pw.SizedBox(height: 14),
            _qr(upiUri, upiId!.trim(), m(net)),
          ],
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
