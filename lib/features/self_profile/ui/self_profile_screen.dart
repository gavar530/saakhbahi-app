import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/money/money.dart';
import '../../../core/security/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../widgets/glass_card/glass_card.dart';
import '../data/self_profile_vault_repository.dart';
import '../models/career_and_business_profile.dart';
import '../models/expense_and_emi_profile.dart';
import '../models/income_profile.dart';
import '../models/self_profile_bundle.dart';

const _gold = Color(0xFFC9A24B);

enum _Exit { save, discard, stay }

enum _Kind { text, money, count }

class _Field {
  const _Field(
    this.label,
    this.icon, {
    this.kind = _Kind.text,
    this.required = true,
    this.initial = '',
  });
  final String label;
  final IconData icon;
  final _Kind kind;
  final bool required;
  final String initial;
}

Money? _tryMoney(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return Money.zero;
  final d = double.tryParse(s);
  if (d == null || d < 0) return null;
  try {
    return Money.parseRupees(s);
  } catch (_) {
    return null;
  }
}

String _rupeeText(Money m) => !m.isPositive
    ? ''
    : (m.paise % 100 == 0
        ? (m.paise ~/ 100).toString()
        : (m.paise / 100).toStringAsFixed(2));

InputDecoration _deco(BuildContext c, String label, IconData? icon,
    {String? error}) {
  final s = Theme.of(c).colorScheme;
  return InputDecoration(
    labelText: label,
    errorText: error,
    prefixIcon: icon == null ? null : Icon(icon, size: 20),
    filled: true,
    fillColor: s.onSurface.withValues(alpha: 0.05),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: _gold.withValues(alpha: 0.8), width: 1.4),
    ),
  );
}

/// Bottom-sheet form. Owns its controllers (no use-after-dispose crashes).
class _FormSheet extends StatefulWidget {
  const _FormSheet({
    required this.title,
    required this.fields,
    required this.hi,
  });
  final String title;
  final List<_Field> fields;
  final bool hi;

  @override
  State<_FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<_FormSheet> {
  late final List<TextEditingController> _ctrls = [
    for (final f in widget.fields) TextEditingController(text: f.initial),
  ];
  late final List<String?> _errors =
      List<String?>.filled(widget.fields.length, null);

  @override
  void dispose() {
    for (final c in _ctrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    var ok = true;
    for (var i = 0; i < widget.fields.length; i++) {
      final f = widget.fields[i];
      final v = _ctrls[i].text.trim();
      String? err;
      if (v.isEmpty) {
        if (f.required) err = widget.hi ? 'यह ज़रूरी है' : 'Required';
      } else if (f.kind == _Kind.money) {
        final d = double.tryParse(v);
        if (d == null || d <= 0) {
          err = widget.hi ? 'सही राशि लिखें' : 'Enter a valid amount';
        }
      } else if (f.kind == _Kind.count) {
        final n = int.tryParse(v);
        if (n == null || n < 1 || n > 600) {
          err = widget.hi ? '1 से 600 के बीच लिखें' : 'Enter 1 to 600';
        }
      }
      _errors[i] = err;
      if (err != null) ok = false;
    }
    setState(() {});
    if (ok) Navigator.of(context).pop([for (final c in _ctrls) c.text.trim()]);
  }

  @override
  Widget build(BuildContext context) {
    final last = widget.fields.length - 1;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 4, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            for (var i = 0; i < widget.fields.length; i++) ...[
              TextField(
                controller: _ctrls[i],
                autofocus: i == 0,
                textInputAction:
                    i == last ? TextInputAction.done : TextInputAction.next,
                onSubmitted: i == last ? (_) => _submit() : null,
                keyboardType: switch (widget.fields[i].kind) {
                  _Kind.money =>
                    const TextInputType.numberWithOptions(decimal: true),
                  _Kind.count => TextInputType.number,
                  _Kind.text => TextInputType.text,
                },
                inputFormatters: switch (widget.fields[i].kind) {
                  _Kind.money => [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                    ],
                  _Kind.count => [FilteringTextInputFormatter.digitsOnly],
                  _Kind.text => null,
                },
                onChanged: (_) {
                  if (_errors[i] != null) setState(() => _errors[i] = null);
                },
                decoration: _deco(context, widget.fields[i].label,
                    widget.fields[i].icon,
                    error: _errors[i]),
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(widget.hi ? 'रद्द करें' : 'Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _submit,
                    child: Text(widget.hi ? 'जोड़ें' : 'Add'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Self Profile (Identity, Income, Expenses/EMIs, Career/Business).
class SelfProfileScreen extends ConsumerStatefulWidget {
  const SelfProfileScreen({super.key});

  @override
  ConsumerState<SelfProfileScreen> createState() => _SelfProfileScreenState();
}

class _SelfProfileScreenState extends ConsumerState<SelfProfileScreen> {
  SelfProfileBundle _bundle = SelfProfileBundle.empty();
  bool _loading = true;
  bool _loadFailed = false;
  bool _saving = false;
  bool _dirty = false;
  String? _nameError;

  // Refreshed on every build; read by dialogs/callbacks.
  bool _hi = true;
  bool _low = false;
  String _t(String h, String e) => _hi ? h : e;

  final _nameCtrl = TextEditingController();
  final _detailsCtrl = TextEditingController();
  final _salaryCtrl = TextEditingController();
  final _expenseCtrl = TextEditingController();
  final _sectorCtrl = TextEditingController();
  final _govtDeptCtrl = TextEditingController();
  final _govtPostCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [
      _nameCtrl,
      _detailsCtrl,
      _salaryCtrl,
      _expenseCtrl,
      _sectorCtrl,
      _govtDeptCtrl,
      _govtPostCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final loaded = await ref.read(selfProfileVaultRepositoryProvider).load();
      if (!mounted) return;
      _bundle = loaded;
      _nameCtrl.text = loaded.identity.fullName;
      _detailsCtrl.text = loaded.identity.headlineOrDetails ?? '';
      _salaryCtrl.text = _rupeeText(loaded.income.monthlySalary);
      _expenseCtrl.text =
          _rupeeText(loaded.expensesAndEmis.monthlyLivingExpenses);
      _sectorCtrl.text = loaded.career.primarySector;
      _govtDeptCtrl.text = loaded.career.govtDepartment ?? '';
      _govtPostCtrl.text = loaded.career.govtDesignation ?? '';
      setState(() {
        _loading = false;
        _dirty = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadFailed = true;
        });
      }
    }
  }

  /// Bundle + whatever is typed right now: drives the live snapshot and save.
  SelfProfileBundle _draft() {
    String? opt(TextEditingController c) {
      final s = c.text.trim();
      return s.isEmpty ? null : s;
    }

    return _bundle.copyWith(
      identity: _bundle.identity.copyWith(
        fullName: _nameCtrl.text.trim(),
        headlineOrDetails: opt(_detailsCtrl),
      ),
      income: _bundle.income
          .copyWith(monthlySalary: _tryMoney(_salaryCtrl.text) ?? Money.zero),
      expensesAndEmis: _bundle.expensesAndEmis.copyWith(
          monthlyLivingExpenses: _tryMoney(_expenseCtrl.text) ?? Money.zero),
      career: _bundle.career.copyWith(
        primarySector: _sectorCtrl.text.trim(),
        govtDepartment: opt(_govtDeptCtrl),
        govtDesignation: opt(_govtPostCtrl),
      ),
    );
  }

  void _touch() => setState(() => _dirty = true);

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void _apply(SelfProfileBundle next, {bool undo = false}) {
    final prev = _bundle;
    setState(() {
      _bundle = next;
      _dirty = true;
    });
    if (undo) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(_t('हटा दिया गया', 'Removed')),
          action: SnackBarAction(
            label: _t('वापस लाएँ', 'Undo'),
            onPressed: () => setState(() => _bundle = prev),
          ),
        ));
    }
  }

  Future<bool> _save() async {
    if (_nameCtrl.text.trim().isEmpty) {
      setState(() => _nameError = _t('नाम ज़रूरी है', 'Name is required'));
      _toast(_t('कृपया पूरा नाम लिखें', 'Please enter your full name'));
      return false;
    }
    if (_tryMoney(_salaryCtrl.text) == null ||
        _tryMoney(_expenseCtrl.text) == null) {
      _toast(_t('सैलरी/खर्च की राशि सही लिखें',
          'Please enter a valid salary / expense amount'));
      return false;
    }
    setState(() {
      _saving = true;
      _nameError = null;
    });
    try {
      final updated = _draft();
      await ref.read(selfProfileVaultRepositoryProvider).save(updated);
      if (!mounted) return true;
      setState(() {
        _bundle = updated;
        _dirty = false;
      });
      _toast(_t('सेल्फ प्रोफाइल एन्क्रिप्टेड वॉल्ट में सहेजी गई।',
          'Self profile saved to encrypted vault.'));
      return true;
    } catch (e) {
      _toast(e.toString());
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _onBackAttempt() async {
    final choice = await showDialog<_Exit>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.edit_note_rounded),
        title: Text(_t('बदलाव सहेजें?', 'Save changes?')),
        content: Text(_t('आपके कुछ बदलाव अभी सहेजे नहीं गए हैं।',
            'You have changes that are not saved yet.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(_Exit.stay),
              child: Text(_t('रुकें', 'Stay'))),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(_Exit.discard),
              child: Text(_t('छोड़ें', 'Discard'))),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(_Exit.save),
              child: Text(_t('सहेजें', 'Save'))),
        ],
      ),
    );
    if (!mounted || choice == null || choice == _Exit.stay) return;
    if (choice == _Exit.save && !await _save()) return;
    if (!mounted) return;
    setState(() => _dirty = false);
    Navigator.of(context).pop();
  }

  Future<List<String>?> _sheet(String title, List<_Field> fields) =>
      showModalBottomSheet<List<String>>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => _FormSheet(title: title, fields: fields, hi: _hi),
      );

  String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

  Future<void> _addIncome() async {
    final v = await _sheet(_t('आय का नया स्रोत', 'Add income source'), [
      _Field(_t('स्रोत का नाम (किराया, साइड काम…)', 'Source name'),
          Icons.work_history_outlined),
      _Field(_t('मासिक आय (₹)', 'Monthly amount (₹)'), Icons.currency_rupee,
          kind: _Kind.money),
    ]);
    final amt = v == null ? null : _tryMoney(v[1]);
    if (v == null || amt == null) return;
    _apply(_bundle.copyWith(
      income: _bundle.income.copyWith(additionalSources: [
        ..._bundle.income.additionalSources,
        IncomeSourceItem(
            id: _newId(), title: v[0], category: 'other', monthlyAmount: amt),
      ]),
    ));
  }

  Future<void> _addEmi() async {
    final v = await _sheet(_t('नई EMI जोड़ें', 'Add running EMI'), [
      _Field(_t('EMI का नाम (होम / बाइक / फोन)', 'EMI name'),
          Icons.account_balance_outlined),
      _Field(_t('मासिक EMI (₹)', 'Monthly EMI (₹)'), Icons.currency_rupee,
          kind: _Kind.money),
      _Field(_t('बाकी महीने', 'Remaining months'), Icons.timelapse_rounded,
          kind: _Kind.count, initial: '12'),
    ]);
    final amt = v == null ? null : _tryMoney(v[1]);
    if (v == null || amt == null) return;
    _apply(_bundle.copyWith(
      expensesAndEmis: _bundle.expensesAndEmis.copyWith(activeEmis: [
        ..._bundle.expensesAndEmis.activeEmis,
        EmiEntry(
          id: _newId(),
          name: v[0],
          monthlyEmi: amt,
          remainingMonths: int.tryParse(v[2]) ?? 1,
        ),
      ]),
    ));
  }

  Future<void> _addPrivateJob() async {
    final v = await _sheet(_t('नई प्राइवेट जॉब', 'Add private job'), [
      _Field(_t('कंपनी का नाम', 'Company name'), Icons.business_outlined),
      _Field(_t('पद (Role)', 'Job role'), Icons.badge_outlined,
          required: false),
      _Field(_t('सेक्टर (IT, रिटेल…)', 'Sector'), Icons.category_outlined,
          required: false),
    ]);
    if (v == null) return;
    _apply(_bundle.copyWith(
      career: _bundle.career.copyWith(privateJobs: [
        ..._bundle.career.privateJobs,
        PrivateJobEntry(
            id: _newId(), companyName: v[0], roleTitle: v[1], sector: v[2]),
      ]),
    ));
  }

  Future<void> _addBusiness() async {
    final v = await _sheet(_t('नया व्यवसाय', 'Add self business'), [
      _Field(_t('व्यवसाय / दुकान का नाम', 'Business name'),
          Icons.storefront_outlined),
      _Field(_t('सेक्टर (रिटेल, कृषि…)', 'Sector'), Icons.category_outlined,
          required: false),
    ]);
    if (v == null) return;
    _apply(_bundle.copyWith(
      career: _bundle.career.copyWith(selfBusinesses: [
        ..._bundle.career.selfBusinesses,
        SelfBusinessEntry(id: _newId(), businessName: v[0], sector: v[1]),
      ]),
    ));
  }

  // ───────────────────────── UI ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    _hi = prefs.locale.languageCode == 'hi';
    _low = prefs.lowRamMode;

    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_loadFailed) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 40),
              const SizedBox(height: 12),
              Text(_t('प्रोफाइल लोड नहीं हो सकी', 'Could not load profile')),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: Text(_t('फिर कोशिश करें', 'Try again')),
              ),
            ],
          ),
        ),
      );
    }

    final d = _draft();
    final scheme = Theme.of(context).colorScheme;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBackAttempt();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_t('मेरी सेल्फ प्रोफाइल', 'My Self Profile'))),
        bottomNavigationBar: _saveBar(),
        body: GradientScaffoldBackground(
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              _hero(d, scheme),
              const SizedBox(height: 16),
              _identitySection(),
              _incomeSection(d),
              _expenseSection(d),
              _careerSection(d),
            ],
          ),
        ),
      ),
    );
  }

  Widget _saveBar() {
    return Material(
      elevation: 10,
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: FilledButton.icon(
            onPressed: (_saving || !_dirty) ? null : _save,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(_dirty ? Icons.lock_outline : Icons.check_circle_outline),
            label: Text(_dirty
                ? _t('वॉल्ट में सुरक्षित सहेजें', 'Save to secure vault')
                : _t('सब कुछ सहेजा हुआ है', 'All changes saved')),
          ),
        ),
      ),
    );
  }

  Widget _hero(SelfProfileBundle d, ColorScheme scheme) {
    final income = d.income.totalMonthlyIncome;
    final out = d.expensesAndEmis.totalMonthlyOutflow;
    final net = d.netMonthlySavings;
    final ratio = income.paise > 0 ? out.paise / income.paise : null;
    final barColor = ratio == null
        ? scheme.outline
        : ratio <= 0.5
            ? SaakhColors.receiveGreen
            : ratio <= 0.8
                ? SaakhColors.giveOrange
                : scheme.error;
    final name = _nameCtrl.text.trim();
    final initial =
        name.isEmpty ? '?' : String.fromCharCode(name.runes.first).toUpperCase();
    final th = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary.withValues(alpha: 0.16),
            SaakhColors.accentTeal.withValues(alpha: 0.08),
          ],
        ),
        border: Border.all(color: _gold.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _gold.withValues(alpha: 0.14),
                  border: Border.all(color: _gold, width: 1.5),
                ),
                child: Text(initial,
                    style: th.titleLarge?.copyWith(
                        color: _gold, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? _t('आपका नाम', 'Your name') : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          th.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.lock_outline, size: 14, color: _gold),
                        const SizedBox(width: 4),
                        Text(_t('एन्क्रिप्टेड वॉल्ट', 'Encrypted vault'),
                            style: th.bodySmall),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text(_t('शुद्ध मासिक बचत', 'Net monthly savings'),
              style: th.labelLarge),
          const SizedBox(height: 4),
          Text(
            net.formatInr(),
            style: th.displaySmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: net.paise < 0 ? scheme.error : SaakhColors.receiveGreen,
            ),
          ),
          const SizedBox(height: 14),
          if (ratio != null) ...[
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: ratio.clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: v,
                  minHeight: 8,
                  color: barColor,
                  backgroundColor: scheme.onSurface.withValues(alpha: 0.08),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _t('खर्च + EMI आपकी आय का ${(ratio * 100).round()}% है',
                  'Spending + EMIs are ${(ratio * 100).round()}% of income'),
              style: th.bodySmall,
            ),
          ] else
            Text(_t('सैलरी या आय जोड़ें, ताकि बचत का हिसाब दिखे',
                'Add salary or income to see your savings'),
                style: th.bodySmall),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  icon: Icons.south_west_rounded,
                  color: SaakhColors.receiveGreen,
                  label: _t('कुल आय', 'Income'),
                  value: income.formatInr(),
                  note:
                      '${d.income.totalEarningSourcesCount} ${_t('स्रोत', 'sources')}',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Stat(
                  icon: Icons.north_east_rounded,
                  color: SaakhColors.giveOrange,
                  label: _t('खर्च + EMI', 'Outflow'),
                  value: out.formatInr(),
                  note: '${d.expensesAndEmis.activeEmiCount} EMI',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _section({
    required IconData icon,
    required String title,
    Widget? action,
    required List<Widget> children,
  }) {
    final th = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GlassCard(
        lowRamMode: _low,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: SaakhColors.accentTeal.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 20, color: SaakhColors.accentTeal),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(title,
                      style: th.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold)),
                ),
                if (action != null) action,
              ],
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _addBtn(VoidCallback onTap, String tip) => IconButton.filledTonal(
        tooltip: tip,
        onPressed: onTap,
        icon: const Icon(Icons.add_rounded),
      );

  Widget _empty(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(text,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall),
      );

  Widget _gap() => const SizedBox(height: 12);

  Widget _identitySection() => _section(
        icon: Icons.person_outline_rounded,
        title: _t('मेरा परिचय', 'Identity'),
        children: [
          TextField(
            controller: _nameCtrl,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) {
              if (_nameError != null) _nameError = null;
              _touch();
            },
            decoration: _deco(context, _t('पूरा नाम', 'Full name'),
                Icons.person_outline,
                error: _nameError),
          ),
          _gap(),
          TextField(
            controller: _detailsCtrl,
            maxLines: 2,
            onChanged: (_) => _touch(),
            decoration: _deco(
                context, _t('अतिरिक्त विवरण', 'Personal details / bio'), null),
          ),
        ],
      );

  Widget _moneyField(TextEditingController c, String label, IconData icon) =>
      TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
        onChanged: (_) => _touch(),
        decoration: _deco(context, label, icon),
      );

  Widget _incomeSection(SelfProfileBundle d) {
    final items = d.income.additionalSources;
    return _section(
      icon: Icons.account_balance_wallet_outlined,
      title: _t('आय', 'Income'),
      action: _addBtn(_addIncome, _t('आय का स्रोत जोड़ें', 'Add income source')),
      children: [
        _moneyField(_salaryCtrl, _t('मासिक सैलरी (₹)', 'Monthly salary (₹)'),
            Icons.currency_rupee),
        _gap(),
        if (items.isEmpty)
          _empty(_t('अभी कोई अतिरिक्त आय स्रोत नहीं',
              'No additional income sources yet'))
        else
          for (var i = 0; i < items.length; i++)
            _ItemRow(
              icon: Icons.trending_up_rounded,
              title: items[i].title,
              trailing: items[i].monthlyAmount.formatInr(),
              tooltip: _t('हटाएँ', 'Remove'),
              onDelete: () => _apply(
                _bundle.copyWith(
                  income: _bundle.income.copyWith(
                    additionalSources: [..._bundle.income.additionalSources]
                      ..removeAt(i),
                  ),
                ),
                undo: true,
              ),
            ),
      ],
    );
  }

  Widget _expenseSection(SelfProfileBundle d) {
    final emis = d.expensesAndEmis.activeEmis;
    final now = DateTime.now();
    return _section(
      icon: Icons.receipt_long_outlined,
      title: _t('खर्च और EMI', 'Expenses & EMIs'),
      action: _addBtn(_addEmi, _t('EMI जोड़ें', 'Add EMI')),
      children: [
        _moneyField(_expenseCtrl, _t('मासिक खर्च (₹)', 'Monthly expenses (₹)'),
            Icons.shopping_bag_outlined),
        _gap(),
        if (emis.isEmpty)
          _empty(_t('कोई चालू EMI नहीं', 'No running EMIs'))
        else
          for (var i = 0; i < emis.length; i++)
            _ItemRow(
              icon: Icons.event_repeat_rounded,
              title: emis[i].name,
              subtitle:
                  '${emis[i].remainingMonths} ${_t('महीने बाकी', 'months left')} • ${_t('खत्म', 'ends')} ${DateFormat('MMM yyyy').format(DateTime(now.year, now.month + emis[i].remainingMonths))}',
              trailing: '${emis[i].monthlyEmi.formatInr()}/${_t('माह', 'mo')}',
              tooltip: _t('हटाएँ', 'Remove'),
              onDelete: () => _apply(
                _bundle.copyWith(
                  expensesAndEmis: _bundle.expensesAndEmis.copyWith(
                    activeEmis: [..._bundle.expensesAndEmis.activeEmis]
                      ..removeAt(i),
                  ),
                ),
                undo: true,
              ),
            ),
      ],
    );
  }

  Widget _careerSection(SelfProfileBundle d) {
    final types = <(EmploymentType, IconData, String, String)>[
      (EmploymentType.governmentJob, Icons.account_balance_outlined,
          'सरकारी नौकरी', 'Government job'),
      (EmploymentType.privateJob, Icons.work_outline, 'प्राइवेट जॉब',
          'Private job'),
      (EmploymentType.selfBusiness, Icons.storefront_outlined,
          'स्वयं का व्यवसाय', 'Self business'),
      (EmploymentType.mixed, Icons.layers_outlined, 'जॉब + व्यवसाय',
          'Job + business'),
      (EmploymentType.other, Icons.more_horiz_rounded, 'अन्य', 'Other'),
    ];
    final jobs = d.career.privateJobs;
    final biz = d.career.selfBusinesses;
    final th = Theme.of(context).textTheme;

    String join(Iterable<String?> parts) => parts
        .whereType<String>()
        .where((s) => s.trim().isNotEmpty)
        .join(' • ');

    return _section(
      icon: Icons.work_outline_rounded,
      title: _t('करियर और व्यवसाय', 'Career & business'),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in types)
              ChoiceChip(
                avatar: Icon(t.$2, size: 18),
                label: Text(_t(t.$3, t.$4)),
                selected: d.career.employmentType == t.$1,
                onSelected: (_) => _apply(_bundle.copyWith(
                    career: _bundle.career.copyWith(employmentType: t.$1))),
              ),
          ],
        ),
        _gap(),
        TextField(
          controller: _sectorCtrl,
          onChanged: (_) => _touch(),
          decoration: _deco(context,
              _t('किस सेक्टर में कार्यरत हैं?', 'Work sector'),
              Icons.category_outlined),
        ),
        if (d.career.employmentType == EmploymentType.governmentJob) ...[
          _gap(),
          TextField(
            controller: _govtDeptCtrl,
            onChanged: (_) => _touch(),
            decoration: _deco(context, _t('सरकारी विभाग', 'Government department'),
                Icons.apartment_outlined),
          ),
          _gap(),
          TextField(
            controller: _govtPostCtrl,
            onChanged: (_) => _touch(),
            decoration: _deco(context, _t('पद (Designation)', 'Designation'),
                Icons.badge_outlined),
          ),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text(
                  '${_t('प्राइवेट जॉब', 'Private jobs')} (${jobs.length})',
                  style: th.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
            ),
            _addBtn(_addPrivateJob, _t('जॉब जोड़ें', 'Add job')),
          ],
        ),
        const SizedBox(height: 8),
        if (jobs.isEmpty)
          _empty(_t('कोई जॉब नहीं जोड़ी गई', 'No jobs added'))
        else
          for (var i = 0; i < jobs.length; i++)
            _ItemRow(
              icon: Icons.business_center_outlined,
              title: jobs[i].companyName,
              subtitle: join([jobs[i].roleTitle, jobs[i].sector]),
              tooltip: _t('हटाएँ', 'Remove'),
              onDelete: () => _apply(
                _bundle.copyWith(
                  career: _bundle.career.copyWith(
                    privateJobs: [..._bundle.career.privateJobs]..removeAt(i),
                  ),
                ),
                undo: true,
              ),
            ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                  '${_t('बिज़नेस', 'Businesses')} (${biz.length})',
                  style: th.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
            ),
            _addBtn(_addBusiness, _t('बिज़नेस जोड़ें', 'Add business')),
          ],
        ),
        const SizedBox(height: 8),
        if (biz.isEmpty)
          _empty(_t('कोई बिज़नेस नहीं जोड़ा गया', 'No businesses added'))
        else
          for (var i = 0; i < biz.length; i++)
            _ItemRow(
              icon: Icons.storefront_outlined,
              title: biz[i].businessName,
              subtitle: join([biz[i].sector]),
              tooltip: _t('हटाएँ', 'Remove'),
              onDelete: () => _apply(
                _bundle.copyWith(
                  career: _bundle.career.copyWith(
                    selfBusinesses: [..._bundle.career.selfBusinesses]
                      ..removeAt(i),
                  ),
                ),
                undo: true,
              ),
            ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.note,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String note;

  @override
  Widget build(BuildContext context) {
    final th = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Expanded(
                child: Text(label,
                    style: th.labelMedium, overflow: TextOverflow.ellipsis)),
          ]),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: th.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold, color: color)),
          ),
          Text(note, style: th.bodySmall),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.icon,
    required this.title,
    required this.tooltip,
    required this.onDelete,
    this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailing;
  final String tooltip;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final th = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: SaakhColors.accentTeal),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: th.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: th.bodySmall),
              ],
            ),
          ),
          if (trailing != null)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(trailing!,
                  style: th.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
            ),
          IconButton(
            tooltip: tooltip,
            visualDensity: VisualDensity.compact,
            onPressed: onDelete,
            icon: const Icon(Icons.close_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}
