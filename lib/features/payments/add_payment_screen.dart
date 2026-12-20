import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/money/loan_ledger_engine.dart';
import '../../core/money/money.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/ui_helpers.dart';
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
  static final _moneyFormatters = <TextInputFormatter>[
    // digits with at most two decimals, nothing else (no minus, no letters)
    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
  ];

  final _amountCtrl = TextEditingController();
  final _waiverCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  DateTime _paymentDate = DateTime.now();
  PaymentAllocationMode _allocation = PaymentAllocationMode.interestFirst;
  String _paymentMode = 'cash';
  bool _showWaiver = false;
  bool _saving = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _waiverCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  // ───────────────────────── helpers ─────────────────────────

  bool get _dirty =>
      _amountCtrl.text.trim().isNotEmpty ||
      _waiverCtrl.text.trim().isNotEmpty ||
      _noteCtrl.text.trim().isNotEmpty;

  /// Empty text -> Money.zero, invalid text -> null (never throws).
  Money? _parse(String raw) {
    var t = raw.trim().replaceAll(',', '');
    if (t.endsWith('.')) t = t.substring(0, t.length - 1);
    if (t.isEmpty) return Money.zero;
    try {
      return Money.parseRupees(t);
    } catch (_) {
      return null;
    }
  }

  void _setAmount(int paise, {PaymentAllocationMode? mode}) {
    HapticFeedback.selectionClick();
    setState(() {
      _amountCtrl.text = paiseToInputText(paise);
      _amountCtrl.selection =
          TextSelection.collapsed(offset: _amountCtrl.text.length);
      if (mode != null) _allocation = mode;
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _paymentDate.isAfter(now) ? now : _paymentDate,
      firstDate: DateTime(2000),
      lastDate: now, // a payment cannot be in the future
    );
    if (picked == null || !mounted) return;
    setState(() {
      // keep the current time-of-day so same-day payments stay in order
      _paymentDate =
          DateTime(picked.year, picked.month, picked.day, now.hour, now.minute);
    });
  }

  Future<bool> _confirmDiscard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('Discard payment?', 'भुगतान छोड़ें?')),
        content: Text(ctx.tr(
          'The details you entered will be lost.',
          'आपकी दर्ज की गई जानकारी हट जाएगी।',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(ctx.tr('Keep editing', 'सुधारें')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(ctx.tr('Discard', 'छोड़ें')),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _save() async {
    if (_saving) return; // double-tap guard

    final amount = _parse(_amountCtrl.text);
    final waiver = _parse(_waiverCtrl.text);
    if (amount == null || waiver == null) return;
    if (amount.paise == 0 && waiver.paise == 0) return;

    final outstanding =
        widget.loanWithSummary.summary.totalOutstanding.paise;
    if (amount.paise + waiver.paise > outstanding) return;

    FocusScope.of(context).unfocus();
    HapticFeedback.mediumImpact();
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
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(context.tr('Payment recorded', 'भुगतान दर्ज हो गया')),
        ));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: SaakhColors.dangerRed,
          content: Text(
            '${context.tr('Could not save payment', 'भुगतान सेव नहीं हो सका')}: $e',
          ),
        ));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ───────────────────────── UI pieces ─────────────────────────

  Widget _label(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: Theme.of(context)
              .textTheme
              .labelLarge
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
      );

  Widget _miniStat(BuildContext context, String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
        ],
      );

  Widget _kv(String k, String v, {bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(child: Text(k)),
            const SizedBox(width: 12),
            Text(
              v,
              style: TextStyle(
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final summary = widget.loanWithSummary.summary;
    final textTheme = Theme.of(context).textTheme;
    final lowRam = prefs.lowRamMode;

    final outstanding = summary.totalOutstanding.paise;
    final remainingPrincipal = summary.remainingPrincipal.paise;
    final remainingInterest = summary.remainingInterest.paise;
    final personName = widget.loanWithSummary.person?.name;

    // ── live validation ──
    final amount = _parse(_amountCtrl.text);
    final waiver = _parse(_waiverCtrl.text);
    final amountPaise = amount?.paise ?? 0;
    final waiverPaise = waiver?.paise ?? 0;

    String? amountError;
    String? waiverError;
    if (amount == null) {
      amountError = context.tr('Enter a valid amount', 'सही राशि दर्ज करें');
    }
    if (waiver == null) {
      waiverError = context.tr('Enter a valid amount', 'सही राशि दर्ज करें');
    }
    if (amount != null &&
        waiver != null &&
        amountPaise + waiverPaise > outstanding) {
      amountError = context.tr(
        'Amount + waiver cannot be more than the outstanding balance',
        'राशि और छूट मिलाकर बकाया से ज़्यादा नहीं हो सकती',
      );
    }

    final hasValue = amount != null &&
        waiver != null &&
        amountError == null &&
        (amountPaise > 0 || waiverPaise > 0);
    final canSave = hasValue && !_saving && outstanding > 0;

    PaymentSplitResult? split;
    if (hasValue) {
      try {
        split = LoanLedgerEngine.previewPaymentSplit(
          currentRemainingPrincipal: summary.remainingPrincipal,
          currentRemainingInterest: summary.remainingInterest,
          paymentAmount: amount,
          waiverAmount: waiver,
          allocationMode: _allocation,
        );
      } catch (_) {
        split = null;
      }
    }
    final remainingAfter =
        math.max(0, outstanding - amountPaise - waiverPaise);

    final modes = <(String, IconData, String)>[
      ('cash', Icons.payments_outlined, l10n.modeCash),
      ('upi', Icons.qr_code_2_rounded, 'UPI'),
      ('bank', Icons.account_balance_outlined, l10n.modeBank),
    ];

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await _confirmDiscard();
        if (leave && mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.addPaymentBtn)),
        body: GradientScaffoldBackground(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  children: [
                    // ── 1. Balance summary ──
                    GlassCard(
                      lowRamMode: lowRam,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (personName != null && personName.isNotEmpty) ...[
                            Row(
                              children: [
                                const Icon(Icons.person_outline,
                                    size: 18, color: SaakhColors.accentTeal),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    personName,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                          ],
                          Text(l10n.totalOutstandingLabel,
                              style: textTheme.bodySmall),
                          const SizedBox(height: 2),
                          Text(
                            summary.totalOutstanding.formatInr(),
                            style: textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: outstanding > 0
                                  ? SaakhColors.giveOrange
                                  : SaakhColors.receiveGreen,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _miniStat(
                                  context,
                                  l10n.principalShort,
                                  summary.remainingPrincipal.formatInr(),
                                ),
                              ),
                              Expanded(
                                child: _miniStat(
                                  context,
                                  l10n.interestShort,
                                  summary.remainingInterest.formatInr(),
                                ),
                              ),
                            ],
                          ),
                          if (outstanding <= 0) ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                const Icon(Icons.check_circle,
                                    size: 18, color: SaakhColors.receiveGreen),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(context.tr(
                                    'Nothing is outstanding on this loan.',
                                    'इस उधार में कुछ बकाया नहीं है।',
                                  )),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // ── 2. Payment form ──
                    GlassCard(
                      lowRamMode: lowRam,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _amountCtrl,
                            enabled: outstanding > 0 && !_saving,
                            autofocus: true,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            textInputAction: TextInputAction.next,
                            inputFormatters: _moneyFormatters,
                            onChanged: (_) => setState(() {}),
                            style: textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                            decoration: InputDecoration(
                              labelText: l10n.amountLabel,
                              prefixIcon: const Icon(Icons.currency_rupee),
                              errorText: amountError,
                              errorMaxLines: 2,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              ActionChip(
                                avatar: const Icon(Icons.done_all, size: 18),
                                label: Text(l10n.fullPaymentBtn),
                                onPressed: outstanding > 0 && !_saving
                                    ? () => _setAmount(outstanding)
                                    : null,
                              ),
                              ActionChip(
                                label: Text(context.tr('Half', 'आधा')),
                                onPressed: outstanding > 0 && !_saving
                                    ? () => _setAmount((outstanding / 2).round())
                                    : null,
                              ),
                              if (remainingInterest > 0)
                                ActionChip(
                                  label: Text(context.tr(
                                      'Interest only', 'सिर्फ़ ब्याज')),
                                  onPressed: _saving
                                      ? null
                                      : () => _setAmount(
                                            remainingInterest,
                                            mode: PaymentAllocationMode
                                                .interestFirst,
                                          ),
                                ),
                              if (remainingPrincipal > 0)
                                ActionChip(
                                  label: Text(context.tr(
                                      'Principal only', 'सिर्फ़ मूलधन')),
                                  onPressed: _saving
                                      ? null
                                      : () => _setAmount(
                                            remainingPrincipal,
                                            mode: PaymentAllocationMode
                                                .principalFirst,
                                          ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // waiver (optional)
                          if (!_showWaiver)
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton.icon(
                                onPressed: outstanding > 0 && !_saving
                                    ? () => setState(() => _showWaiver = true)
                                    : null,
                                icon: const Icon(Icons.discount_outlined,
                                    size: 18),
                                label: Text(context.tr(
                                    'Add waiver (discount)', 'छूट जोड़ें')),
                              ),
                            )
                          else ...[
                            const SizedBox(height: 4),
                            TextField(
                              controller: _waiverCtrl,
                              enabled: !_saving,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              inputFormatters: _moneyFormatters,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                labelText: l10n.waiverLabel,
                                prefixIcon:
                                    const Icon(Icons.discount_outlined),
                                errorText: waiverError,
                                suffixIcon: IconButton(
                                  tooltip: context.tr('Remove', 'हटाएँ'),
                                  icon: const Icon(Icons.close),
                                  onPressed: () => setState(() {
                                    _waiverCtrl.clear();
                                    _showWaiver = false;
                                  }),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),

                          // payment date
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            leading: const Icon(Icons.event_outlined,
                                color: SaakhColors.accentTeal),
                            title: Text(
                                context.tr('Payment date', 'भुगतान की तारीख')),
                            subtitle: Text(
                              DateFormat('dd MMM yyyy').format(_paymentDate),
                            ),
                            trailing: const Icon(Icons.edit_calendar_outlined),
                            onTap: _saving ? null : _pickDate,
                          ),
                          const Divider(height: 20),

                          // payment mode
                          _label(context, l10n.paymentModeLabel),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final m in modes)
                                ChoiceChip(
                                  avatar: Icon(m.$2, size: 18),
                                  label: Text(m.$3),
                                  selected: _paymentMode == m.$1,
                                  onSelected: _saving
                                      ? null
                                      : (_) {
                                          HapticFeedback.selectionClick();
                                          setState(() => _paymentMode = m.$1);
                                        },
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // allocation
                          _label(context, l10n.allocationModeLabel),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ChoiceChip(
                                label: Text(l10n.allocateInterestFirst),
                                selected: _allocation ==
                                    PaymentAllocationMode.interestFirst,
                                onSelected: _saving
                                    ? null
                                    : (_) => setState(() => _allocation =
                                        PaymentAllocationMode.interestFirst),
                              ),
                              ChoiceChip(
                                label: Text(l10n.allocatePrincipalFirst),
                                selected: _allocation ==
                                    PaymentAllocationMode.principalFirst,
                                onSelected: _saving
                                    ? null
                                    : (_) => setState(() => _allocation =
                                        PaymentAllocationMode.principalFirst),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          TextField(
                            controller: _noteCtrl,
                            enabled: !_saving,
                            minLines: 1,
                            maxLines: 3,
                            maxLength: 200,
                            textCapitalization: TextCapitalization.sentences,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: l10n.privateNotesLabel,
                              prefixIcon: const Icon(Icons.sticky_note_2_outlined),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ── 3. Live preview ──
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: !hasValue
                          ? const SizedBox(width: double.infinity)
                          : Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: SaakhColors.accentTeal
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: SaakhColors.accentTeal
                                        .withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      context.tr('This payment will be split as',
                                          'यह भुगतान ऐसे बँटेगा'),
                                      style: textTheme.labelLarge?.copyWith(
                                          fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 8),
                                    if (split != null) ...[
                                      _kv(l10n.principalShort,
                                          split.principalApplied.formatInr()),
                                      _kv(l10n.interestShort,
                                          split.interestApplied.formatInr()),
                                    ],
                                    if (waiverPaise > 0)
                                      _kv(l10n.waiverLabel,
                                          formatPaiseInr(waiverPaise)),
                                    const Divider(height: 18),
                                    _kv(
                                      context.tr('Balance after payment',
                                          'भुगतान के बाद बाकी'),
                                      formatPaiseInr(remainingAfter),
                                      bold: true,
                                      color: remainingAfter == 0
                                          ? SaakhColors.receiveGreen
                                          : null,
                                    ),
                                    if (remainingAfter == 0) ...[
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          const Icon(Icons.verified_outlined,
                                              size: 18,
                                              color: SaakhColors.receiveGreen),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(context.tr(
                                              'This loan will be fully settled.',
                                              'यह उधार पूरी तरह चुकता हो जाएगा।',
                                            )),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),

              // ── sticky save bar ──
              SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: canSave ? _save : null,
                    icon: _saving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : const Icon(Icons.check_rounded),
                    label: Text(
                      amountPaise > 0 && amountError == null
                          ? '${l10n.saveBtn} • ${formatPaiseInr(amountPaise)}'
                          : l10n.saveBtn,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
