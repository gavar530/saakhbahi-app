import 'dart:convert';
import 'dart:typed_data';

import 'package:intl/intl.dart';

import '../../features/dashboard/accounting_providers.dart';

/// Generates Excel-compatible UTF-8 BOM CSV exports with formula-injection protection.
class CsvExportService {
  static Uint8List buildLoansCsvBytes(List<LoanWithSummary> items) {
    final dateFmt = DateFormat('yyyy-MM-dd');
    final buf = StringBuffer();
    buf.writeln(
      'Date,Person,Direction,Reason,Principal_INR,Interest_Accrued_INR,Paid_INR,Waiver_INR,Remaining_Balance_INR,Due_Date,Status',
    );

    for (final item in items) {
      final row = [
        dateFmt.format(item.loan.transactionDate),
        item.person?.name ?? '#${item.loan.personId}',
        item.isGiven ? 'Given' : 'Taken',
        item.loan.reason ?? '',
        _paiseToDecimal(item.summary.originalPrincipal.paise),
        _paiseToDecimal(item.summary.totalInterestAccrued.paise),
        _paiseToDecimal(item.summary.totalPaid.paise),
        _paiseToDecimal(item.summary.totalWaiver.paise),
        _paiseToDecimal(item.summary.totalOutstanding.paise),
        item.loan.dueDate != null ? dateFmt.format(item.loan.dueDate!) : '',
        item.summary.status.dbValue,
      ];
      buf.writeln(row.map(_escapeCsvCell).join(','));
    }

    // Prepend UTF-8 BOM so Microsoft Excel displays Hindi Devanagari cleanly.
    final utf8Bytes = utf8.encode(buf.toString());
    return Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8Bytes]);
  }

  static String _paiseToDecimal(int paise) {
    final sign = paise < 0 ? '-' : '';
    final abs = paise.abs();
    final rupees = abs ~/ 100;
    final rem = (abs % 100).toString().padLeft(2, '0');
    return '$sign$rupees.$rem';
  }

  static String _escapeCsvCell(String raw) {
    var safe = raw.replaceAll('\r', ' ').replaceAll('\n', ' ');
    // Mitigate Excel formula injection (=, +, -, @)
    if (safe.isNotEmpty && '=+-@'.contains(safe[0])) {
      safe = "'$safe";
    }
    if (safe.contains(',') || safe.contains('"')) {
      safe = '"${safe.replaceAll('"', '""')}"';
    }
    return safe;
  }
}
