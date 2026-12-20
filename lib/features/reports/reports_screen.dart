import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/money/money.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/pdf/csv_export_service.dart';
import '../../services/pdf/pdf_report_service.dart';
import '../../services/share/message_composer_service.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../dashboard/accounting_providers.dart';
import '../dashboard/loan_ext.dart';

enum _Dir { all, given, taken }

enum _St { all, pending, overdue, settled }

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  int? _selectedPersonId;
  int? _selectedYear;
  _Dir _dir = _Dir.all;
  _St _st = _St.all;
  final _upiCtrl = TextEditingController();
  bool _exporting = false;

  @override
  void dispose() {
    _upiCtrl.dispose();
    super.dispose();
  }

  bool _match(LoanWithSummary i) {
    if (_selectedPersonId != null && i.loan.personId != _selectedPersonId) {
      return false;
    }
    if (_selectedYear != null && i.loan.transactionDate.year != _selectedYear) {
      return false;
    }
    if (_dir == _Dir.given && !i.isGiven) return false;
    if (_dir == _Dir.taken && i.isGiven) return false;
    return switch (_st) {
      _St.all => true,
      _St.pending => !i.isSettled,
      _St.overdue => i.isOverdue,
      _St.settled => i.isSettled,
    };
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

  Future<void> _run(Future<void> Function() job) async {
    if (!await _confirmUnencryptedExport()) return;
    setState(() => _exporting = true);
    try {
      await job();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Export failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  String _stamp() => DateFormat('yyyyMMdd_HHmm').format(DateTime.now());

  String get _title =>
      _selectedYear != null ? 'Statement $_selectedYear' : 'Full Ledger Statement';

  Future<String> _myName() async {
    final db = await ref.read(appDatabaseProvider.future);
    return (await db.getUserProfile())?.fullName ?? '';
  }

  String _filterNote(List persons) {
    final parts = <String>[];
    if (_selectedPersonId != null) {
      for (final p in persons) {
        if (p.id == _selectedPersonId) parts.add('Person: ${p.name}');
      }
    }
    if (_selectedYear != null) parts.add('Year: $_selectedYear');
    if (_dir != _Dir.all) parts.add('Type: ${_dir == _Dir.given ? "Given" : "Taken"}');
    if (_st != _St.all) parts.add('Status: ${_st.name}');
    return parts.isEmpty ? 'All entries' : parts.join(' • ');
  }

  String _lang() => ref.read(appPreferencesProvider).locale.languageCode;

  Future<void> _exportPdf(List<LoanWithSummary> filtered, List persons) =>
      _run(() async {
        final name = await _myName();
        final note = _filterNote(persons);
        final bytes = await PdfReportService.generateStatementPdf(
          title: _title,
          items: filtered,
          myName: name,
          upiId: _upiCtrl.text,
          filterNote: note,
        );
        final file = await PdfReportService.writeTempExportFile(
          bytes: bytes,
          fileName: 'saakhbahi_statement_${_stamp()}.pdf',
        );
        await SharePlus.instance.share(ShareParams(
          files: [XFile(file.path)],
          subject: 'SaakhBahi PDF Statement',
          text: MessageComposerService.statementShareText(
            title: _title,
            items: filtered,
            myName: name,
            languageCode: _lang(),
            filterNote: note,
            maxLines: 15,
          ),
        ));
      });

  Future<void> _exportCsv(List<LoanWithSummary> filtered) => _run(() async {
        final bytes = CsvExportService.buildLoansCsvBytes(filtered);
        final file = await PdfReportService.writeTempExportFile(
          bytes: bytes,
          fileName: 'saakhbahi_export_${_stamp()}.csv',
        );
        await SharePlus.instance.share(ShareParams(
          files: [XFile(file.path)],
          subject: 'SaakhBahi Excel CSV Export',
        ));
      });

  Future<void> _shareText(List<LoanWithSummary> filtered, List persons) =>
      _run(() async {
        final name = await _myName();
        await SharePlus.instance.share(ShareParams(
          subject: 'SaakhBahi — $_title',
          text: MessageComposerService.statementShareText(
            title: _title,
            items: filtered,
            myName: name,
            languageCode: _lang(),
            filterNote: _filterNote(persons),
          ),
        ));
      });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final hi = prefs.locale.languageCode == 'hi';
    String t(String h, String e) => hi ? h : e;
    final persons = ref.watch(activePersonsProvider).value ?? const [];
    final allLoans = ref.watch(allLoanSummariesProvider).value ?? const [];

    final years = allLoans
        .map((l) => l.loan.transactionDate.year)
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a));

    final filtered = allLoans.where(_match).toList();

    int receive = 0, give = 0, interest = 0, paid = 0, overdue = 0;
    for (final item in filtered) {
      final out = item.summary.totalOutstanding.paise;
      item.isGiven ? receive += out : give += out;
      interest += item.summary.totalInterestAccrued.paise;
      paid += item.summary.totalPaid.paise;
      if (item.isOverdue) overdue++;
    }
    final net = receive - give;
    final maxBar =
        [receive, give, interest, paid, 1].reduce((a, b) => a > b ? a : b);
    final canExport = !_exporting && filtered.isNotEmpty;

    String dirLabel(_Dir d) => switch (d) {
          _Dir.all => l10n.allOption,
          _Dir.given => t('दिया', 'Given'),
          _Dir.taken => t('लिया', 'Taken'),
        };
    String stLabel(_St s) => switch (s) {
          _St.all => l10n.allOption,
          _St.pending => t('बाकी', 'Pending'),
          _St.overdue => t('लेट', 'Overdue'),
          _St.settled => t('चुकता', 'Settled'),
        };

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
                          value: null, child: Text(l10n.allOption)),
                      ...persons.map((p) => DropdownMenuItem<int?>(
                          value: p.id, child: Text(p.name))),
                    ],
                    onChanged: (v) => setState(() => _selectedPersonId = v),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int?>(
                    initialValue: _selectedYear,
                    decoration: InputDecoration(labelText: l10n.filterByYear),
                    items: [
                      DropdownMenuItem<int?>(
                          value: null, child: Text(l10n.allOption)),
                      ...years.map((y) =>
                          DropdownMenuItem<int?>(value: y, child: Text('$y'))),
                    ],
                    onChanged: (v) => setState(() => _selectedYear = v),
                  ),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    for (final d in _Dir.values)
                      ChoiceChip(
                        label: Text(dirLabel(d)),
                        selected: _dir == d,
                        onSelected: (_) => setState(() => _dir = d),
                      ),
                  ]),
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    for (final s in _St.values)
                      ChoiceChip(
                        label: Text(stLabel(s)),
                        selected: _st == s,
                        onSelected: (_) => setState(() => _st = s),
                      ),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(l10n.reportChartTitle,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      Text('${filtered.length} ${t("एंट्री", "entries")}',
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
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
                  const SizedBox(height: 10),
                  _BarRow(
                    label: t('कुल भुगतान', 'Total paid'),
                    value: Money(paid).formatInr(),
                    ratio: paid / maxBar,
                    color: Colors.blueGrey,
                  ),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(t('नेट स्थिति', 'Net position'),
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(Money(net).formatInr(),
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: net >= 0
                                  ? SaakhColors.receiveGreen
                                  : SaakhColors.giveOrange)),
                    ],
                  ),
                  if (overdue > 0) ...[
                    const SizedBox(height: 6),
                    Text('⚠ ${t("लेट एंट्री", "Overdue entries")}: $overdue',
                        style: const TextStyle(color: Colors.redAccent)),
                  ],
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
                      helperText: t(
                          'एक ही व्यक्ति चुनने पर PDF में UPI QR जुड़ेगा',
                          'UPI QR is added when a single person is selected'),
                      prefixIcon: const Icon(Icons.qr_code_2),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed:
                        canExport ? () => _exportPdf(filtered, persons) : null,
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: Text(l10n.exportPdfStatementBtn),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: canExport ? () => _exportCsv(filtered) : null,
                    icon: const Icon(Icons.table_chart_outlined),
                    label: Text(l10n.exportCsvBtn),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed:
                        canExport ? () => _shareText(filtered, persons) : null,
                    icon: const Icon(Icons.share_outlined),
                    label: Text(t('पूरा सारांश शेयर करें', 'Share full summary')),
                  ),
                  if (_exporting)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: LinearProgressIndicator(),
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
            Text(value,
                style: TextStyle(color: color, fontWeight: FontWeight.bold)),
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
