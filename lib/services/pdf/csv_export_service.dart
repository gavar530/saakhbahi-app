import 'dart:convert';
import 'dart:typed_data';

import 'package:intl/intl.dart';

import '../../features/dashboard/accounting_providers.dart';
import '../../features/dashboard/loan_ext.dart';

/// Excel-compatible UTF-8 BOM CSV with full details, totals row and
/// formula-injection protection (applied to text cells only, so negative
/// numbers stay numeric).
class CsvExportService {
  static const _headers = [
    'Entry_ID', 'Date', 'Person', 'Phone', 'Email', 'Direction', 'Reason',
    'Principal_INR', 'Interest_Accrued_INR', 'Paid_INR', 'Waiver_INR',
    'Remaining_Principal_INR', 'Remaining_Interest_INR', 'Balance_INR',
    'Net_Position_INR', 'Due_Date', 'Days_Overdue', 'Status',
  ];

  static Uint8List buildLoansCsvBytes(
    List<LoanWithSummary> items, {
    bool includeTotals = true,
  }) {
    final df = DateFormat('yyyy-MM-dd');
    final buf = StringBuffer()..writeln(_headers.join(','));
    int prin = 0, intr = 0, paid = 0, waiv = 0, rp = 0, ri = 0, net = 0;

    final sorted = [...items]
      ..sort((a, b) => a.loan.transactionDate.compareTo(b.loan.transactionDate));

    for (final i in sorted) {
      final s = i.summary;
      final out = s.totalOutstanding.paise;
      final signed = i.isGiven ? out : -out;
      prin += s.originalPrincipal.paise;
      intr += s.totalInterestAccrued.paise;
      paid += s.totalPaid.paise;
      waiv += s.totalWaiver.paise;
      rp += s.remainingPrincipal.paise;
      ri += s.remainingInterest.paise;
      net += signed;

      buf.writeln([
        _text('${i.loan.id}'),
        df.format(i.loan.transactionDate),
        _text(i.partyName),
        _text(i.person?.phone ?? ''),
        _text(i.person?.email ?? ''),
        i.isGiven ? 'Given' : 'Taken',
        _text(i.loan.reason ?? ''),
        _dec(s.originalPrincipal.paise),
        _dec(s.totalInterestAccrued.paise),
        _dec(s.totalPaid.paise),
        _dec(s.totalWaiver.paise),
        _dec(s.remainingPrincipal.paise),
        _dec(s.remainingInterest.paise),
        _dec(out),
        _dec(signed),
        i.loan.dueDate != null ? df.format(i.loan.dueDate!) : '',
        '${i.daysOverdue}',
        i.statusLabel,
      ].join(','));
    }

    if (includeTotals && sorted.isNotEmpty) {
      buf.writeln([
        '', '', _text('TOTAL (${sorted.length} entries)'), '', '', '', '',
        _dec(prin), _dec(intr), _dec(paid), _dec(waiv), _dec(rp), _dec(ri),
        '', _dec(net), '', '', '',
      ].join(','));
    }

    // UTF-8 BOM so Excel shows Hindi (Devanagari) correctly.
    return Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(buf.toString())]);
  }

  static String _dec(int paise) {
    final sign = paise < 0 ? '-' : '';
    final a = paise.abs();
    return '$sign${a ~/ 100}.${(a % 100).toString().padLeft(2, '0')}';
  }

  static String _text(String raw) {
    var s = raw.replaceAll(RegExp(r'[\r\n\t]+'), ' ').trim();
    if (s.isNotEmpty && '=+-@'.contains(s[0])) s = "'$s";
    if (s.contains(',') || s.contains('"')) {
      s = '"${s.replaceAll('"', '""')}"';
    }
    return s;
  }
}
