import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money/loan_ledger_engine.dart';
import '../../core/money/money.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../dashboard/accounting_providers.dart';

class AddPaymentScreen extends ConsumerStatefulWidget {
  final LoanWithSummary loanWithSummary;

  const AddPaymentScreen({super.key, required this.loanWithSummary});

  @override
  ConsumerState<AddPaymentScreen> createState() => _AddPaymentScreenState();
}

class _AddPaymentScreenState extends ConsumerState<AddPaymentScreen> {
  final _amountCtrl = TextEditingController();
  final _waiverCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  DateTime _paymentDate = DateTime.now();
  PaymentAllocationMode _allocation = PaymentAllocationMode.interestFirst;
  String _paymentMode = 'cash';
  bool _saving = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _waiverCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _fillFullPayment() {
    final total = widget.loanWithSummary.summary.totalOutstanding;
    _amountCtrl.text = (total.paise / 100).toStringAsFixed(
      total.paise % 100 == 0 ? 0 : 2,
    );
    setState(() {});
  }

  Future<void> _save() async {
    final amount = _amountCtrl.text.trim().isEmpty
        ? Money.zero
        : Money.parseRupees(_amountCtrl.text);
    final waiver = _waiverCtrl.text.trim().isEmpty
        ? Money.zero
        : Money.parseRupees(_waiverCtrl.text);
    if (amount.isZero && waiver.isZero) return;

    setState(() => _saving = true);
    try {
      final db = await ref.read(appDatabaseProvider.future);
      await db.recordPayment(
        loanId: widget.loanWithSummary.loan.id,
        amount: amount,
        paymentDate: _paymentDate,
        allocationMode: _allocation,
        waiver: waiver,
        paymentMode: _paymentMode,
        note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
      );
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final summary = widget.loanWithSummary.summary;

    PaymentSplitResult? splitPreview;
    try {
      final amt = _amountCtrl.text.trim().isEmpty
          ? Money.zero
          : Money.parseRupees(_amountCtrl.text);
      final wvr = _waiverCtrl.text.trim().isEmpty
          ? Money.zero
          : Money.parseRupees(_waiverCtrl.text);
      splitPreview = LoanLedgerEngine.previewPaymentSplit(
        currentRemainingPrincipal: summary.remainingPrincipal,
        currentRemainingInterest: summary.remainingInterest,
        paymentAmount: amt,
        waiverAmount: wvr,
        allocationMode: _allocation,
      );
    } catch (_) {}

    return Scaffold(
      appBar: AppBar(title: Text(l10n.addPaymentBtn)),
      body: GradientScaffoldBackground(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${l10n.totalOutstandingLabel}: ${summary.totalOutstanding.formatInr()}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      TextButton(
                        onPressed: _fillFullPayment,
                        child: Text(l10n.fullPaymentBtn),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _amountCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: '${l10n.amountLabel} (₹)',
                      prefixIcon: const Icon(Icons.currency_rupee),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _waiverCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: '${l10n.waiverLabel} (₹)',
                      prefixIcon: const Icon(Icons.discount_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<PaymentAllocationMode>(
                    initialValue: _allocation,
                    decoration:
                        InputDecoration(labelText: l10n.allocationModeLabel),
                    items: [
                      DropdownMenuItem(
                        value: PaymentAllocationMode.interestFirst,
                        child: Text(l10n.allocateInterestFirst),
                      ),
                      DropdownMenuItem(
                        value: PaymentAllocationMode.principalFirst,
                        child: Text(l10n.allocatePrincipalFirst),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _allocation = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _paymentMode,
                    decoration:
                        InputDecoration(labelText: l10n.paymentModeLabel),
                    items: [
                      DropdownMenuItem(value: 'cash', child: Text(l10n.modeCash)),
                      const DropdownMenuItem(value: 'upi', child: Text('UPI')),
                      DropdownMenuItem(value: 'bank', child: Text(l10n.modeBank)),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _paymentMode = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _noteCtrl,
                    decoration: InputDecoration(labelText: l10n.privateNotesLabel),
                  ),
                  if (splitPreview != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: SaakhColors.accentTeal.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${l10n.principalShort}: ${splitPreview.principalApplied.formatInr()}  •  ${l10n.interestShort}: ${splitPreview.interestApplied.formatInr()}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : Text(l10n.saveBtn),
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
