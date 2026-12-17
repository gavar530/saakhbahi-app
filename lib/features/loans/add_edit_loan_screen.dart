import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/database/app_database.dart';
import '../../core/money/interest_calculator.dart';
import '../../core/money/money.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../dashboard/accounting_providers.dart';

class AddEditLoanScreen extends ConsumerStatefulWidget {
  final int? preselectedPersonId;
  final bool embeddedInTab;

  const AddEditLoanScreen({
    super.key,
    this.preselectedPersonId,
    this.embeddedInTab = false,
  });

  @override
  ConsumerState<AddEditLoanScreen> createState() => _AddEditLoanScreenState();
}

class _AddEditLoanScreenState extends ConsumerState<AddEditLoanScreen> {
  final _formKey = GlobalKey<FormState>();
  int? _personId;
  String _direction = 'given';
  final _amountCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  final _rateCtrl = TextEditingController();
  final _collateralCtrl = TextEditingController();
  final _witnessCtrl = TextEditingController();

  DateTime _transactionDate = DateTime.now();
  DateTime? _dueDate;
  InterestMode _interestMode = InterestMode.none;
  InterestType _interestType = InterestType.simple;
  TimeCalcMode _timeCalcMode = TimeCalcMode.fullMonths;
  String _paymentMode = 'cash';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _personId = widget.preselectedPersonId;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _reasonCtrl.dispose();
    _rateCtrl.dispose();
    _collateralCtrl.dispose();
    _witnessCtrl.dispose();
    super.dispose();
  }

  int _parseRateBps() {
    final text = _rateCtrl.text.trim();
    if (text.isEmpty || _interestMode == InterestMode.none) return 0;
    final parsed = double.tryParse(text);
    if (parsed == null || parsed <= 0) return 0;
    return (parsed * 100).round();
  }

  Future<void> _pickDate({required bool isDue}) async {
    final initial = isDue ? (_dueDate ?? DateTime.now()) : _transactionDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        if (isDue) {
          _dueDate = picked;
        } else {
          _transactionDate = picked;
        }
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _personId == null) return;
    setState(() => _saving = true);
    try {
      final money = Money.parseRupees(_amountCtrl.text);
      final db = await ref.read(appDatabaseProvider.future);
      await db.createLoan(
        LoansCompanion.insert(
          personId: _personId!,
          direction: _direction,
          principalPaise: money.paise,
          transactionDate: _transactionDate,
          reason: Value(
            _reasonCtrl.text.trim().isEmpty ? null : _reasonCtrl.text.trim(),
          ),
          interestMode: Value(_interestMode.dbValue),
          interestType: Value(_interestType.dbValue),
          interestRateBps: Value(_parseRateBps()),
          timeCalcMode: Value(_timeCalcMode.dbValue),
          dueDate: Value(_dueDate),
          paymentMode: Value(_paymentMode),
          collateralDesc: Value(
            _collateralCtrl.text.trim().isEmpty
                ? null
                : _collateralCtrl.text.trim(),
          ),
          witnessName: Value(
            _witnessCtrl.text.trim().isEmpty ? null : _witnessCtrl.text.trim(),
          ),
        ),
      );
      if (!mounted) return;
      if (widget.embeddedInTab) {
        _amountCtrl.clear();
        _reasonCtrl.clear();
        _rateCtrl.clear();
        _collateralCtrl.clear();
        _witnessCtrl.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).entrySavedMsg)),
        );
      } else {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final persons = ref.watch(activePersonsProvider).value ?? const <Person>[];

    // Live 1-month / due-date interest preview
    Money? previewInterest;
    try {
      if (_amountCtrl.text.trim().isNotEmpty &&
          _interestMode != InterestMode.none) {
        final principal = Money.parseRupees(_amountCtrl.text);
        final previewEnd = _dueDate ??
            DateTime(
              _transactionDate.year,
              _transactionDate.month + 1,
              _transactionDate.day,
            );
        previewInterest = InterestCalculator.calculate(
          principal: principal,
          mode: _interestMode,
          type: _interestType,
          rateBps: _parseRateBps(),
          timeCalcMode: _timeCalcMode,
          startDate: _transactionDate,
          asOfDate: previewEnd,
        ).interest;
      }
    } catch (_) {}

    final body = Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (widget.embeddedInTab) ...[
            Text(
              l10n.newEntryBtn,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 14),
          ],
          GlassCard(
            lowRamMode: prefs.lowRamMode,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: 'given',
                      icon: const Icon(Icons.south_west_rounded,
                          color: SaakhColors.receiveGreen),
                      label: Text(l10n.moneyGivenLabel),
                    ),
                    ButtonSegment(
                      value: 'taken',
                      icon: const Icon(Icons.north_east_rounded,
                          color: SaakhColors.giveOrange),
                      label: Text(l10n.moneyTakenLabel),
                    ),
                  ],
                  selected: {_direction},
                  onSelectionChanged: (s) =>
                      setState(() => _direction = s.first),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<int>(
                  initialValue: persons.any((p) => p.id == _personId)
                      ? _personId
                      : null,
                  decoration: InputDecoration(
                    labelText: '${l10n.selectPersonLabel} *',
                    prefixIcon: const Icon(Icons.person_outline),
                  ),
                  items: persons
                      .map(
                        (p) => DropdownMenuItem(
                          value: p.id,
                          child: Text(p.name),
                        ),
                      )
                      .toList(),
                  validator: (v) =>
                      v == null ? l10n.requiredFieldError : null,
                  onChanged: (v) => setState(() => _personId = v),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: '${l10n.amountLabel} (₹) *',
                    prefixIcon: const Icon(Icons.currency_rupee),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return l10n.requiredFieldError;
                    }
                    try {
                      final m = Money.parseRupees(v);
                      if (m.paise <= 0) return l10n.invalidAmountError;
                    } catch (_) {
                      return l10n.invalidAmountError;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _reasonCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.reasonLabel,
                    prefixIcon: const Icon(Icons.notes_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickDate(isDue: false),
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(
                          '${l10n.dateLabel}: ${DateFormat('dd/MM/yy').format(_transactionDate)}',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickDate(isDue: true),
                        icon: const Icon(Icons.event_outlined, size: 16),
                        label: Text(
                          _dueDate == null
                              ? l10n.dueDateLabel
                              : DateFormat('dd/MM/yy').format(_dueDate!),
                        ),
                      ),
                    ),
                  ],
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
                DropdownButtonFormField<InterestMode>(
                  initialValue: _interestMode,
                  decoration: InputDecoration(labelText: l10n.interestModeLabel),
                  items: [
                    DropdownMenuItem(
                      value: InterestMode.none,
                      child: Text(l10n.interestNone),
                    ),
                    DropdownMenuItem(
                      value: InterestMode.rupeesPer100PerMonth,
                      child: Text(l10n.interestPer100Month),
                    ),
                    DropdownMenuItem(
                      value: InterestMode.annualPercent,
                      child: Text(l10n.interestAnnualPercent),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _interestMode = v);
                  },
                ),
                if (_interestMode != InterestMode.none) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _rateCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: _interestMode ==
                              InterestMode.rupeesPer100PerMonth
                          ? l10n.ratePer100Hint
                          : l10n.rateAnnualHint,
                      prefixIcon: const Icon(Icons.percent),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<InterestType>(
                          initialValue: _interestType,
                          decoration:
                              InputDecoration(labelText: l10n.interestTypeLabel),
                          items: [
                            DropdownMenuItem(
                              value: InterestType.simple,
                              child: Text(l10n.interestSimple),
                            ),
                            DropdownMenuItem(
                              value: InterestType.compound,
                              child: Text(l10n.interestCompound),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _interestType = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<TimeCalcMode>(
                          initialValue: _timeCalcMode,
                          decoration:
                              InputDecoration(labelText: l10n.timeCalcLabel),
                          items: [
                            DropdownMenuItem(
                              value: TimeCalcMode.fullMonths,
                              child: Text(l10n.timeFullMonths),
                            ),
                            DropdownMenuItem(
                              value: TimeCalcMode.days,
                              child: Text(l10n.timeDays),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _timeCalcMode = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  if (previewInterest != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: SaakhColors.accentTeal.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${l10n.estimatedInterestLabel}: ${previewInterest.formatInr()}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _paymentMode,
                  decoration: InputDecoration(labelText: l10n.paymentModeLabel),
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
                TextFormField(
                  controller: _collateralCtrl,
                  decoration: InputDecoration(labelText: l10n.collateralLabel),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _witnessCtrl,
                  decoration: InputDecoration(labelText: l10n.witnessNameLabel),
                ),
              ],
            ),
          ),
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
    );

    if (widget.embeddedInTab) return body;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.newEntryBtn)),
      body: GradientScaffoldBackground(child: SafeArea(child: body)),
    );
  }
}
