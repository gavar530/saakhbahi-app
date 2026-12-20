import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/database/app_database.dart';
import '../../core/money/interest_calculator.dart';
import '../../core/money/money.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../../widgets/modern/modern_ui.dart';
import '../dashboard/accounting_providers.dart';
import '../persons/add_edit_person_screen.dart';

/// Bilingual helper for the NEW strings in this file (no ARB changes needed).
class _T {
  _T(BuildContext context) : _hi = isHindi(context);

  final bool _hi;

  String get newPerson => _hi ? 'नया व्यक्ति जोड़ें' : 'Add new person';
  String get entryDetails => _hi ? 'लेन-देन का विवरण' : 'Entry details';
  String get interestSection => _hi ? 'ब्याज' : 'Interest';
  String get paymentSection => _hi ? 'भुगतान और अन्य' : 'Payment & more';
  String get optionalDetails => _hi ? 'वैकल्पिक जानकारी' : 'Optional details';
  String get w1 => _hi ? '1 सप्ताह' : '1 week';
  String get d15 => _hi ? '15 दिन' : '15 days';
  String get m1 => _hi ? '1 महीना' : '1 month';
  String get m3 => _hi ? '3 महीने' : '3 months';
  String get m6 => _hi ? '6 महीने' : '6 months';
  String get dueBeforeDate => _hi
      ? 'देय तिथि लेन-देन की तारीख से पहले नहीं हो सकती'
      : "Due date can't be before the entry date";
  String get dueCleared =>
      _hi ? 'देय तिथि हटा दी गई' : 'Due date was cleared';
  String get rateInvalid =>
      _hi ? '0 से बड़ी सही दर डालें' : 'Enter a rate greater than 0';
  String get totalPayable => _hi ? 'कुल देय (अनुमानित)' : 'Total payable (est.)';
  String upTo(String date) => _hi ? '$date तक' : 'Up to $date';
  String get saveFailed =>
      _hi ? 'सेव नहीं हो सका। फिर कोशिश करें।' : "Couldn't save. Please try again.";
  String get discardTitle => _hi ? 'बदलाव छोड़ें?' : 'Discard this entry?';
  String get discardBody => _hi
      ? 'आपकी भरी हुई जानकारी मिट जाएगी।'
      : 'The details you entered will be lost.';
  String get discard => _hi ? 'छोड़ दें' : 'Discard';
  String get keepEditing => _hi ? 'संपादन जारी रखें' : 'Keep editing';
  String get pickContact => _hi ? 'कॉन्टैक्ट से चुनें' : 'Pick from contacts';
  String get contactsUnavailable =>
      _hi ? 'कॉन्टैक्ट नहीं खुल सके' : "Couldn't open contacts";
}

const int _kAddNew = -1;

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
  static final RegExp _decimal2 = RegExp(r'^\d*\.?\d{0,2}');

  final _formKey = GlobalKey<FormState>();
  final FlutterNativeContactPicker _contactPicker = FlutterNativeContactPicker();

  int _formEpoch = 0; // bumping this rebuilds (= resets) all form fields
  int? _personId;
  String _direction = 'given';

  final _amountCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  final _rateCtrl = TextEditingController();
  final _collateralCtrl = TextEditingController();
  final _witnessCtrl = TextEditingController();

  late final Listenable _inputs = Listenable.merge(<Listenable>[
    _amountCtrl,
    _reasonCtrl,
    _rateCtrl,
    _collateralCtrl,
    _witnessCtrl,
  ]);

  DateTime _transactionDate = DateUtils.dateOnly(DateTime.now());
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

  // ───────────────────────── helpers ─────────────────────────

  bool get _hasInput =>
      _amountCtrl.text.trim().isNotEmpty ||
      _reasonCtrl.text.trim().isNotEmpty ||
      _collateralCtrl.text.trim().isNotEmpty ||
      _witnessCtrl.text.trim().isNotEmpty ||
      (_personId != null && _personId != widget.preselectedPersonId);

  int _parseRateBps() {
    final text = _rateCtrl.text.trim();
    if (text.isEmpty || _interestMode == InterestMode.none) return 0;
    final parsed = double.tryParse(text);
    if (parsed == null || parsed <= 0) return 0;
    return (parsed * 100).round();
  }

  static DateTime _addMonths(DateTime d, int months) {
    final total = d.month - 1 + months;
    final year = d.year + total ~/ 12;
    final month = total % 12 + 1;
    final lastDay = DateUtils.getDaysInMonth(year, month);
    return DateTime(year, month, d.day < lastDay ? d.day : lastDay);
  }

  static String _paiseToText(int paise) {
    final rupees = paise ~/ 100;
    final rem = paise % 100;
    return rem == 0 ? '$rupees' : '$rupees.${rem.toString().padLeft(2, '0')}';
  }

  Money? _amountOrNull() {
    final text = _amountCtrl.text.trim();
    if (text.isEmpty) return null;
    try {
      final m = Money.parseRupees(text);
      return m.paise > 0 ? m : null;
    } catch (_) {
      return null;
    }
  }

  ({Money interest, Money total, DateTime end})? _preview() {
    if (_interestMode == InterestMode.none) return null;
    final principal = _amountOrNull();
    final bps = _parseRateBps();
    if (principal == null || bps <= 0) return null;
    try {
      final end = _dueDate ?? _addMonths(_transactionDate, 1);
      final interest = InterestCalculator.calculate(
        principal: principal,
        mode: _interestMode,
        type: _interestType,
        rateBps: bps,
        timeCalcMode: _timeCalcMode,
        startDate: _transactionDate,
        asOfDate: end,
      ).interest;
      return (
        interest: interest,
        total: Money(principal.paise + interest.paise),
        end: end,
      );
    } catch (_) {
      return null;
    }
  }

  void _addAmount(int rupees) {
    var current = 0;
    final text = _amountCtrl.text.trim();
    if (text.isNotEmpty) {
      try {
        current = Money.parseRupees(text).paise;
      } catch (_) {}
    }
    _amountCtrl.text = _paiseToText(current + rupees * 100);
    _amountCtrl.selection =
        TextSelection.collapsed(offset: _amountCtrl.text.length);
    HapticFeedback.selectionClick();
  }

  void _setDue(DateTime date) {
    HapticFeedback.selectionClick();
    setState(() => _dueDate = DateUtils.dateOnly(date));
  }

  // ───────────────────────── pickers ─────────────────────────

  Future<void> _pickDate({required bool isDue}) async {
    final first = isDue ? _transactionDate : DateTime(2000);
    var initial = isDue
        ? (_dueDate ?? _addMonths(_transactionDate, 1))
        : _transactionDate;
    if (initial.isBefore(first)) initial = first;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;

    final day = DateUtils.dateOnly(picked);
    final t = _T(context);
    setState(() {
      if (isDue) {
        _dueDate = day;
      } else {
        _transactionDate = day;
        final due = _dueDate;
        if (due != null && due.isBefore(day)) {
          _dueDate = null;
          showAppSnack(context, t.dueCleared);
        }
      }
    });
  }

  Future<int?> _pickPerson(List<Person> persons) async {
    final result = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: FractionallySizedBox(
          heightFactor: 0.85,
          child: _PersonPickerSheet(persons: persons, selectedId: _personId),
        ),
      ),
    );
    if (result == null || !mounted) return null;
    if (result != _kAddNew) return result;

    // "Add new person" → create, then auto-select the newly added one.
    final before = persons.map((p) => p.id).toSet();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AddEditPersonScreen()),
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted) return null;
    final after = ref.read(activePersonsProvider).value ?? const <Person>[];
    final added = after.where((p) => !before.contains(p.id)).toList();
    return added.length == 1 ? added.first.id : null;
  }

  Future<void> _pickWitnessFromContacts() async {
    final t = _T(context);
    try {
      final c = await _contactPicker.selectContact();
      final name = c?.fullName?.trim();
      if (name != null && name.isNotEmpty) {
        _witnessCtrl.text = name;
        HapticFeedback.mediumImpact();
      }
    } catch (e, st) {
      debugPrint('Contact picker failed: $e\n$st');
      if (mounted) showAppSnack(context, t.contactsUnavailable);
    }
  }

  // ───────────────────────── save ─────────────────────────

  Future<void> _save() async {
    if (_saving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final t = _T(context);

    if (!_formKey.currentState!.validate()) {
      HapticFeedback.heavyImpact();
      return;
    }
    final personId = _personId;
    if (personId == null) return;

    final due = _dueDate;
    if (due != null && due.isBefore(_transactionDate)) {
      showAppSnack(context, t.dueBeforeDate);
      return;
    }

    setState(() => _saving = true);
    try {
      final money = Money.parseRupees(_amountCtrl.text);
      final db = await ref.read(appDatabaseProvider.future);
      await db.createLoan(
        LoansCompanion.insert(
          personId: personId,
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
          dueDate: Value(due),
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
      HapticFeedback.mediumImpact();

      if (widget.embeddedInTab) {
        _amountCtrl.clear();
        _reasonCtrl.clear();
        _rateCtrl.clear();
        _collateralCtrl.clear();
        _witnessCtrl.clear();
        setState(() {
          _formEpoch++;
          _personId = widget.preselectedPersonId;
          _direction = 'given';
          _transactionDate = DateUtils.dateOnly(DateTime.now());
          _dueDate = null;
          _interestMode = InterestMode.none;
          _interestType = InterestType.simple;
          _timeCalcMode = TimeCalcMode.fullMonths;
          _paymentMode = 'cash';
        });
        showAppSnack(context, AppLocalizations.of(context).entrySavedMsg);
      } else {
        Navigator.of(context).pop();
      }
    } catch (e, st) {
      debugPrint('Saving entry failed: $e\n$st');
      if (mounted) showAppSnack(context, t.saveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _onBackBlocked() async {
    final t = _T(context);
    final discard = await showConfirm(
      context,
      title: t.discardTitle,
      body: t.discardBody,
      confirmLabel: t.discard,
      cancelLabel: t.keepEditing,
      destructive: true,
    );
    if (discard && mounted) Navigator.of(context).pop();
  }

  // ───────────────────────── UI ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = _T(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final lowRam = ref.watch(appPreferencesProvider).lowRamMode;
    final persons = ref.watch(activePersonsProvider).value ?? const <Person>[];
    final taken = _direction == 'taken';
    final dirColor = taken ? SaakhColors.giveOrange : SaakhColors.receiveGreen;
    final dateFmt = DateFormat('dd MMM yyyy');

    final list = Form(
      key: _formKey,
      child: KeyedSubtree(
        key: ValueKey<int>(_formEpoch),
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            if (widget.embeddedInTab) ...[
              Text(
                l10n.newEntryBtn,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
            ],
            // ── direction ──
            Row(
              children: [
                Expanded(
                  child: _DirectionTile(
                    label: l10n.moneyGivenLabel,
                    icon: Icons.south_west_rounded,
                    color: SaakhColors.receiveGreen,
                    selected: !taken,
                    onTap: () => setState(() => _direction = 'given'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _DirectionTile(
                    label: l10n.moneyTakenLabel,
                    icon: Icons.north_east_rounded,
                    color: SaakhColors.giveOrange,
                    selected: taken,
                    onTap: () => setState(() => _direction = 'taken'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // ── main details ──
            GlassCard(
              lowRamMode: lowRam,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionTitle(
                    icon: Icons.receipt_long_rounded,
                    title: t.entryDetails,
                    color: dirColor,
                  ),
                  const SizedBox(height: 14),
                  FormField<int>(
                    initialValue: _personId,
                    validator: (v) => v == null ? l10n.requiredFieldError : null,
                    builder: (state) {
                      final selected =
                          persons.where((p) => p.id == state.value).firstOrNull;
                      return PressableScale(
                        scale: 0.985,
                        onTap: () async {
                          FocusManager.instance.primaryFocus?.unfocus();
                          final id = await _pickPerson(persons);
                          if (id == null || !mounted) return;
                          state.didChange(id);
                          setState(() => _personId = id);
                        },
                        child: InputDecorator(
                          isEmpty: selected == null,
                          decoration: InputDecoration(
                            labelText: '${l10n.selectPersonLabel} *',
                            prefixIcon: const Icon(Icons.person_outline),
                            suffixIcon:
                                const Icon(Icons.keyboard_arrow_down_rounded),
                            errorText: state.errorText,
                          ),
                          child: selected == null
                              ? const SizedBox(height: 22)
                              : Text(
                                  selected.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _amountCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(_decimal2),
                    ],
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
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
                  AnimatedBuilder(
                    animation: _amountCtrl,
                    builder: (context, child) {
                      final amount = _amountOrNull();
                      return AnimatedSize(
                        duration: const Duration(milliseconds: 200),
                        alignment: Alignment.topLeft,
                        child: amount == null
                            ? const SizedBox(width: double.infinity)
                            : Padding(
                                padding:
                                    const EdgeInsets.only(top: 8, left: 4),
                                child: Text(
                                  amount.formatInr(),
                                  style: TextStyle(
                                    color: dirColor,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      children: [
                        for (final v in const [500, 1000, 5000, 10000, 50000])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: _MiniChip(
                              label: '+${NumberFormat.decimalPattern().format(v)}',
                              onTap: () => _addAmount(v),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _reasonCtrl,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: l10n.reasonLabel,
                      prefixIcon: const Icon(Icons.notes_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _DateTile(
                          label: l10n.dateLabel,
                          value: dateFmt.format(_transactionDate),
                          icon: Icons.calendar_today_rounded,
                          onTap: () => _pickDate(isDue: false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _DateTile(
                          label: l10n.dueDateLabel,
                          value: _dueDate == null
                              ? '—'
                              : dateFmt.format(_dueDate!),
                          icon: Icons.event_rounded,
                          onTap: () => _pickDate(isDue: true),
                          onClear: _dueDate == null
                              ? null
                              : () => setState(() => _dueDate = null),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      children: [
                        for (final p in <(String, DateTime Function())>[
                          (
                            t.w1,
                            () => _transactionDate.add(const Duration(days: 7)),
                          ),
                          (
                            t.d15,
                            () => _transactionDate.add(const Duration(days: 15)),
                          ),
                          (t.m1, () => _addMonths(_transactionDate, 1)),
                          (t.m3, () => _addMonths(_transactionDate, 3)),
                          (t.m6, () => _addMonths(_transactionDate, 6)),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: _MiniChip(
                              label: p.$1,
                              icon: Icons.schedule_rounded,
                              onTap: () => _setDue(p.$2()),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            // ── interest ──
            GlassCard(
              lowRamMode: lowRam,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionTitle(
                    icon: Icons.trending_up_rounded,
                    title: t.interestSection,
                    color: ModernColors.violet,
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<InterestMode>(
                    initialValue: _interestMode,
                    isExpanded: true,
                    decoration:
                        InputDecoration(labelText: l10n.interestModeLabel),
                    items: [
                      DropdownMenuItem(
                        value: InterestMode.none,
                        child: Text(l10n.interestNone),
                      ),
                      DropdownMenuItem(
                        value: InterestMode.rupeesPer100PerMonth,
                        child: Text(
                          l10n.interestPer100Month,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      DropdownMenuItem(
                        value: InterestMode.annualPercent,
                        child: Text(
                          l10n.interestAnnualPercent,
                          overflow: TextOverflow.ellipsis,
                        ),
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
                      textInputAction: TextInputAction.done,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(_decimal2),
                      ],
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      decoration: InputDecoration(
                        labelText:
                            _interestMode == InterestMode.rupeesPer100PerMonth
                                ? l10n.ratePer100Hint
                                : l10n.rateAnnualHint,
                        prefixIcon: const Icon(Icons.percent),
                      ),
                      validator: (v) {
                        if (_interestMode == InterestMode.none) return null;
                        final r = double.tryParse((v ?? '').trim());
                        if (r == null || r <= 0 || r > 1000) {
                          return t.rateInvalid;
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<InterestType>(
                            initialValue: _interestType,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: l10n.interestTypeLabel,
                            ),
                            items: [
                              DropdownMenuItem(
                                value: InterestType.simple,
                                child: Text(
                                  l10n.interestSimple,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              DropdownMenuItem(
                                value: InterestType.compound,
                                child: Text(
                                  l10n.interestCompound,
                                  overflow: TextOverflow.ellipsis,
                                ),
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
                            isExpanded: true,
                            decoration:
                                InputDecoration(labelText: l10n.timeCalcLabel),
                            items: [
                              DropdownMenuItem(
                                value: TimeCalcMode.fullMonths,
                                child: Text(
                                  l10n.timeFullMonths,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              DropdownMenuItem(
                                value: TimeCalcMode.days,
                                child: Text(
                                  l10n.timeDays,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => _timeCalcMode = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    AnimatedBuilder(
                      animation: _inputs,
                      builder: (context, child) {
                        final p = _preview();
                        if (p == null) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: ModernColors.violet.withAlpha(28),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: ModernColors.violet.withAlpha(70),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t.upTo(dateFmt.format(p.end)),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: cs.onSurface.withAlpha(170),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        l10n.estimatedInterestLabel,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      p.interest.formatInr(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(height: 18),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        t.totalPayable,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      p.total.formatInr(),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16,
                                        color: ModernColors.violet,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            // ── payment + optional ──
            GlassCard(
              lowRamMode: lowRam,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionTitle(
                    icon: Icons.account_balance_wallet_rounded,
                    title: t.paymentSection,
                    color: ModernColors.blue,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l10n.paymentModeLabel,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurface.withAlpha(170),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _ModeChip(
                        label: l10n.modeCash,
                        icon: Icons.payments_outlined,
                        selected: _paymentMode == 'cash',
                        onTap: () => setState(() => _paymentMode = 'cash'),
                      ),
                      _ModeChip(
                        label: 'UPI',
                        icon: Icons.qr_code_2_rounded,
                        selected: _paymentMode == 'upi',
                        onTap: () => setState(() => _paymentMode = 'upi'),
                      ),
                      _ModeChip(
                        label: l10n.modeBank,
                        icon: Icons.account_balance_rounded,
                        selected: _paymentMode == 'bank',
                        onTap: () => setState(() => _paymentMode = 'bank'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Theme(
                    data: theme.copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      maintainState: true,
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: EdgeInsets.zero,
                      title: Text(
                        t.optionalDetails,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      children: [
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _collateralCtrl,
                          textInputAction: TextInputAction.next,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            labelText: l10n.collateralLabel,
                            prefixIcon: const Icon(Icons.shield_outlined),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _witnessCtrl,
                          textInputAction: TextInputAction.done,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            labelText: l10n.witnessNameLabel,
                            prefixIcon: const Icon(Icons.visibility_outlined),
                            suffixIcon: IconButton(
                              tooltip: t.pickContact,
                              icon: const Icon(Icons.contacts_rounded),
                              color: SaakhColors.accentTeal,
                              onPressed: _pickWitnessFromContacts,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final saveBar = Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: ElevatedButton.icon(
        onPressed: _saving ? null : _save,
        style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        icon: _saving
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : const Icon(Icons.check_rounded),
        label: Text(l10n.saveBtn),
      ),
    );

    final body = Column(
      children: [
        Expanded(child: list),
        saveBar,
      ],
    );

    if (widget.embeddedInTab) return body;

    return AnimatedBuilder(
      animation: _inputs,
      child: GradientScaffoldBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            scrolledUnderElevation: 0,
            title: Text(l10n.newEntryBtn),
          ),
          body: SafeArea(child: body),
        ),
      ),
      builder: (context, child) => PopScope(
        canPop: !_hasInput || _saving,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) _onBackBlocked();
        },
        child: child!,
      ),
    );
  }
}

// ───────────────────────── Components ─────────────────────────

class _DirectionTile extends StatelessWidget {
  const _DirectionTile({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PressableScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? color.withAlpha(36) : cs.onSurface.withAlpha(14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? color.withAlpha(180) : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          children: [
            IconBubble(icon: icon, color: color, size: 40),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? color : cs.onSurface.withAlpha(200),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        decoration: BoxDecoration(
          color: cs.onSurface.withAlpha(14),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: SaakhColors.accentTeal),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurface.withAlpha(160),
                      fontSize: 11.5,
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ),
            ),
            if (onClear != null)
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: onClear,
              )
            else
              const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({required this.label, required this.onTap, this.icon});

  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PressableScale(
      onTap: onTap,
      scale: 0.94,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: SaakhColors.accentTeal.withAlpha(24),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: SaakhColors.accentTeal.withAlpha(60)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: SaakhColors.accentTeal),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: cs.onSurface.withAlpha(220),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = ModernColors.blue;
    return PressableScale(
      onTap: onTap,
      scale: 0.95,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? color.withAlpha(36) : cs.onSurface.withAlpha(14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? color.withAlpha(170) : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected ? color : cs.onSurface.withAlpha(180),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? color : cs.onSurface.withAlpha(210),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Searchable bottom-sheet person picker (with "add new person").
class _PersonPickerSheet extends StatefulWidget {
  const _PersonPickerSheet({required this.persons, required this.selectedId});

  final List<Person> persons;
  final int? selectedId;

  @override
  State<_PersonPickerSheet> createState() => _PersonPickerSheetState();
}

class _PersonPickerSheetState extends State<_PersonPickerSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = _T(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final query = _q.trim().toLowerCase();
    final filtered = widget.persons.where((p) {
      if (query.isEmpty) return true;
      return p.name.toLowerCase().contains(query) ||
          (p.phone?.toLowerCase().contains(query) ?? false);
    }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: TextField(
            autofocus: false,
            onChanged: (v) => setState(() => _q = v),
            decoration: InputDecoration(
              hintText: l10n.searchPeopleHint,
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: cs.onSurface.withAlpha(16),
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
            children: [
              ListTile(
                leading: IconBubble(
                  icon: Icons.person_add_alt_1_rounded,
                  color: SaakhColors.accentTeal,
                  size: 42,
                ),
                title: Text(
                  t.newPerson,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: SaakhColors.accentTeal,
                  ),
                ),
                onTap: () => Navigator.of(context).pop(_kAddNew),
              ),
              if (filtered.isEmpty && widget.persons.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    l10n.emptyPeopleTitle,
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final p in filtered)
                ListTile(
                  leading: AvatarBubble(
                    initial: initialOf(p.name),
                    color: SaakhColors.accentTeal,
                    size: 42,
                  ),
                  title: Text(
                    p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: (p.phone == null || p.phone!.trim().isEmpty)
                      ? null
                      : Text(p.phone!),
                  trailing: p.id == widget.selectedId
                      ? Icon(
                          Icons.check_circle_rounded,
                          color: SaakhColors.accentTeal,
                        )
                      : null,
                  onTap: () => Navigator.of(context).pop(p.id),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
