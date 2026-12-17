import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/money/money.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/pdf/csv_export_service.dart';
import '../../services/pdf/pdf_report_service.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../dashboard/accounting_providers.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  int? _selectedPersonId;
  int? _selectedYear;
  final _upiCtrl = TextEditingController();
  bool _exporting = false;

  @override
  void dispose() {
    _upiCtrl.dispose();
    super.dispose();
  }

  Future<bool> _confirmUnencryptedExport() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.unencryptedExportTitle),
        content: Text(l10n.unencryptedExportWarning),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancelBtn),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.exportProceedBtn),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _exportPdfStatement(List<LoanWithSummary> filtered) async {
    if (!await _confirmUnencryptedExport()) return;
    setState(() => _exporting = true);
    try {
      final db = await ref.read(appDatabaseProvider.future);
      final profile = await db.getUserProfile();
      final bytes = await PdfReportService.generateStatementPdf(
        title: _selectedYear != null ? 'Statement $_selectedYear' : 'Full Ledger Statement',
        items: filtered,
        myName: profile?.fullName ?? '',
      );
      final file = await PdfReportService.writeTempExportFile(
        bytes: bytes,
        fileName: 'saakhbahi_statement_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], subject: 'SaakhBahi PDF Statement'),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportCsv(List<LoanWithSummary> filtered) async {
    if (!await _confirmUnencryptedExport()) return;
    setState(() => _exporting = true);
    try {
      final bytes = CsvExportService.buildLoansCsvBytes(filtered);
      final file = await PdfReportService.writeTempExportFile(
        bytes: bytes,
        fileName: 'saakhbahi_export_${DateTime.now().millisecondsSinceEpoch}.csv',
      );
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], subject: 'SaakhBahi Excel CSV Export'),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final persons = ref.watch(activePersonsProvider).value ?? const [];
    final allLoans = ref.watch(allLoanSummariesProvider).value ?? const [];

    final years = allLoans
        .map((l) => l.loan.transactionDate.year)
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a));

    final filtered = allLoans.where((item) {
      if (_selectedPersonId != null && item.loan.personId != _selectedPersonId) {
        return false;
      }
      if (_selectedYear != null &&
          item.loan.transactionDate.year != _selectedYear) {
        return false;
      }
      return true;
    }).toList();

    int receive = 0;
    int give = 0;
    int interest = 0;
    for (final item in filtered) {
      final out = item.summary.totalOutstanding.paise;
      if (item.isGiven) {
        receive += out;
      } else {
        give += out;
      }
      interest += item.summary.totalInterestAccrued.paise;
    }
    final maxBar = [receive, give, interest, 1].reduce((a, b) => a > b ? a : b);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.reportsTitle)),
      body: GradientScaffoldBackground(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<int?>(
                    initialValue: _selectedPersonId,
                    decoration: InputDecoration(labelText: l10n.filterByPerson),
                    items: [
                      DropdownMenuItem<int?>(
                        value: null,
                        child: Text(l10n.allOption),
                      ),
                      ...persons.map(
                        (p) => DropdownMenuItem<int?>(
                          value: p.id,
                          child: Text(p.name),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _selectedPersonId = v),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int?>(
                    initialValue: _selectedYear,
                    decoration: InputDecoration(labelText: l10n.filterByYear),
                    items: [
                      DropdownMenuItem<int?>(
                        value: null,
                        child: Text(l10n.allOption),
                      ),
                      ...years.map(
                        (y) => DropdownMenuItem<int?>(
                          value: y,
                          child: Text('$y'),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _selectedYear = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.reportChartTitle,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 14),
                  _BarRow(
                    label: l10n.moneyToReceive,
                    value: Money(receive).formatInr(),
                    ratio: receive / maxBar,
                    color: SaakhColors.receiveGreen,
                  ),
                  const SizedBox(height: 10),
                  _BarRow(
                    label: l10n.moneyToGive,
                    value: Money(give).formatInr(),
                    ratio: give / maxBar,
                    color: SaakhColors.giveOrange,
                  ),
                  const SizedBox(height: 10),
                  _BarRow(
                    label: l10n.interestShort,
                    value: Money(interest).formatInr(),
                    ratio: interest / maxBar,
                    color: SaakhColors.accentTeal,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _upiCtrl,
                    decoration: InputDecoration(
                      labelText: l10n.optionalUpiIdLabel,
                      prefixIcon: const Icon(Icons.qr_code_2),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed:
                        _exporting ? null : () => _exportPdfStatement(filtered),
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: Text(l10n.exportPdfStatementBtn),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _exporting ? null : () => _exportCsv(filtered),
                    icon: const Icon(Icons.table_chart_outlined),
                    label: Text(l10n.exportCsvBtn),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarRow extends StatelessWidget {
  final String label;
  final String value;
  final double ratio;
  final Color color;

  const _BarRow({
    required this.label,
    required this.value,
    required this.ratio,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: ratio.clamp(0.0, 1.0),
            minHeight: 10,
            backgroundColor: Colors.white.withValues(alpha: 0.12),
            color: color,
          ),
        ),
      ],
    );
  }
}
