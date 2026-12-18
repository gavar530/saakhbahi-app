import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/money/money.dart';
import '../../../core/security/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../widgets/glass_card/glass_card.dart';
import '../data/self_profile_vault_repository.dart';
import '../models/career_and_business_profile.dart';
import '../models/expense_and_emi_profile.dart';
import '../models/income_profile.dart';
import '../models/self_profile_bundle.dart';

/// Standalone bilingual Self Profile screen (Identity, Income, Expenses/EMIs, Career/Business).
class SelfProfileScreen extends ConsumerStatefulWidget {
  const SelfProfileScreen({super.key});

  @override
  ConsumerState<SelfProfileScreen> createState() => _SelfProfileScreenState();
}

class _SelfProfileScreenState extends ConsumerState<SelfProfileScreen> {
  SelfProfileBundle _bundle = SelfProfileBundle.empty();
  bool _loading = true;
  bool _saving = false;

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

  Future<void> _load() async {
    final loaded = await ref.read(selfProfileVaultRepositoryProvider).load();
    if (!mounted) return;
    _bundle = loaded;
    _nameCtrl.text = loaded.identity.fullName;
    _detailsCtrl.text = loaded.identity.headlineOrDetails ?? '';
    _salaryCtrl.text = loaded.income.monthlySalary.isPositive
        ? (loaded.income.monthlySalary.paise / 100).toStringAsFixed(0)
        : '';
    _expenseCtrl.text = loaded.expensesAndEmis.monthlyLivingExpenses.isPositive
        ? (loaded.expensesAndEmis.monthlyLivingExpenses.paise / 100)
            .toStringAsFixed(0)
        : '';
    _sectorCtrl.text = loaded.career.primarySector;
    _govtDeptCtrl.text = loaded.career.govtDepartment ?? '';
    _govtPostCtrl.text = loaded.career.govtDesignation ?? '';
    setState(() => _loading = false);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final salary = _salaryCtrl.text.trim().isEmpty
          ? Money.zero
          : Money.parseRupees(_salaryCtrl.text);
      final expense = _expenseCtrl.text.trim().isEmpty
          ? Money.zero
          : Money.parseRupees(_expenseCtrl.text);

      final updated = _bundle.copyWith(
        identity: _bundle.identity.copyWith(
          fullName: _nameCtrl.text.trim(),
          headlineOrDetails: _detailsCtrl.text.trim().isEmpty
              ? null
              : _detailsCtrl.text.trim(),
        ),
        income: _bundle.income.copyWith(monthlySalary: salary),
        expensesAndEmis:
            _bundle.expensesAndEmis.copyWith(monthlyLivingExpenses: expense),
        career: _bundle.career.copyWith(
          primarySector: _sectorCtrl.text.trim(),
          govtDepartment: _govtDeptCtrl.text.trim().isEmpty
              ? null
              : _govtDeptCtrl.text.trim(),
          govtDesignation: _govtPostCtrl.text.trim().isEmpty
              ? null
              : _govtPostCtrl.text.trim(),
        ),
      );

      await ref.read(selfProfileVaultRepositoryProvider).save(updated);
      if (!mounted) return;
      setState(() => _bundle = updated);
      final isHi = ref.read(appPreferencesProvider).locale.languageCode == 'hi';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isHi
                ? 'सेल्फ प्रोफाइल एन्क्रिप्टेड वॉल्ट में सहेजी गई।'
                : 'Self profile saved to encrypted vault.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addIncomeSourceDialog(bool isHi) async {
    final titleCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    final added = await showDialog<IncomeSourceItem>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isHi ? 'आय का नया स्रोत जोड़ें' : 'Add Income Source'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: InputDecoration(
                labelText: isHi ? 'स्रोत का नाम (किराया, साइड काम आदि)' : 'Source Name',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: amtCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: isHi ? 'मासिक आय (₹)' : 'Monthly Amount (₹)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(isHi ? 'रद्द करें' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (titleCtrl.text.trim().isEmpty || amtCtrl.text.trim().isEmpty) {
                return;
              }
              Navigator.of(ctx).pop(
                IncomeSourceItem(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  title: titleCtrl.text.trim(),
                  category: 'other',
                  monthlyAmount: Money.parseRupees(amtCtrl.text),
                ),
              );
            },
            child: Text(isHi ? 'जोड़ें' : 'Add'),
          ),
        ],
      ),
    );
    titleCtrl.dispose();
    amtCtrl.dispose();
    if (added != null) {
      setState(() {
        _bundle = _bundle.copyWith(
          income: _bundle.income.copyWith(
            additionalSources: [..._bundle.income.additionalSources, added],
          ),
        );
      });
    }
  }

  Future<void> _addEmiDialog(bool isHi) async {
    final nameCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    final monthsCtrl = TextEditingController(text: '12');
    final added = await showDialog<EmiEntry>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isHi ? 'नई EMI जोड़ें' : 'Add Running EMI'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                labelText: isHi ? 'EMI का नाम (होम/बाइक/फोन)' : 'EMI Name',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: amtCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: isHi ? 'मासिक EMI (₹)' : 'Monthly EMI (₹)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: monthsCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: isHi ? 'बाकी महीने' : 'Remaining Months',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(isHi ? 'रद्द करें' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty || amtCtrl.text.trim().isEmpty) {
                return;
              }
              Navigator.of(ctx).pop(
                EmiEntry(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  name: nameCtrl.text.trim(),
                  monthlyEmi: Money.parseRupees(amtCtrl.text),
                  remainingMonths: int.tryParse(monthsCtrl.text) ?? 1,
                ),
              );
            },
            child: Text(isHi ? 'जोड़ें' : 'Add'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    amtCtrl.dispose();
    monthsCtrl.dispose();
    if (added != null) {
      setState(() {
        _bundle = _bundle.copyWith(
          expensesAndEmis: _bundle.expensesAndEmis.copyWith(
            activeEmis: [..._bundle.expensesAndEmis.activeEmis, added],
          ),
        );
      });
    }
  }

  Future<void> _addBusinessOrJobDialog({required bool isBusiness, required bool isHi}) async {
    final nameCtrl = TextEditingController();
    final sectorCtrl = TextEditingController();
    final roleCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isBusiness
              ? (isHi ? 'नया व्यवसाय (Business) जोड़ें' : 'Add Self Business')
              : (isHi ? 'नई प्राइवेट जॉब जोड़ें' : 'Add Private Job'),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                labelText: isBusiness
                    ? (isHi ? 'व्यवसाय / दुकान का नाम' : 'Business Name')
                    : (isHi ? 'कंपनी का नाम' : 'Company Name'),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: sectorCtrl,
              decoration: InputDecoration(
                labelText: isHi ? 'सेक्टर (IT, रिटेल, कृषि आदि)' : 'Sector',
              ),
            ),
            if (!isBusiness) ...[
              const SizedBox(height: 10),
              TextField(
                controller: roleCtrl,
                decoration: InputDecoration(
                  labelText: isHi ? 'पद (Role)' : 'Job Role',
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(isHi ? 'रद्द करें' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(isHi ? 'जोड़ें' : 'Add'),
          ),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      setState(() {
        if (isBusiness) {
          _bundle = _bundle.copyWith(
            career: _bundle.career.copyWith(
              selfBusinesses: [
                ..._bundle.career.selfBusinesses,
                SelfBusinessEntry(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  businessName: nameCtrl.text.trim(),
                  sector: sectorCtrl.text.trim(),
                ),
              ],
            ),
          );
        } else {
          _bundle = _bundle.copyWith(
            career: _bundle.career.copyWith(
              privateJobs: [
                ..._bundle.career.privateJobs,
                PrivateJobEntry(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  companyName: nameCtrl.text.trim(),
                  roleTitle: roleCtrl.text.trim(),
                  sector: sectorCtrl.text.trim(),
                ),
              ],
            ),
          );
        }
      });
    }
    nameCtrl.dispose();
    sectorCtrl.dispose();
    roleCtrl.dispose();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _detailsCtrl.dispose();
    _salaryCtrl.dispose();
    _expenseCtrl.dispose();
    _sectorCtrl.dispose();
    _govtDeptCtrl.dispose();
    _govtPostCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final isHi = prefs.locale.languageCode == 'hi';

    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isHi ? 'मेरी सेल्फ प्रोफाइल' : 'My Self Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save_outlined),
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
      body: GradientScaffoldBackground(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Financial Snapshot Card
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isHi ? 'मासिक वित्तीय सारांश' : 'Monthly Financial Snapshot',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${isHi ? "कुल मासिक आय" : "Total Monthly Income"}: ${_bundle.income.totalMonthlyIncome.formatInr()} (${_bundle.income.totalEarningSourcesCount} ${isHi ? "स्रोत" : "sources"})',
                    style: const TextStyle(color: SaakhColors.receiveGreen, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '${isHi ? "कुल मासिक खर्च + EMI" : "Monthly Outflow"}: ${_bundle.expensesAndEmis.totalMonthlyOutflow.formatInr()} (${_bundle.expensesAndEmis.activeEmiCount} EMI)',
                    style: const TextStyle(color: SaakhColors.giveOrange, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '${isHi ? "शुद्ध मासिक बचत" : "Net Monthly Savings"}: ${_bundle.netMonthlySavings.formatInr()}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Identity Section
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _nameCtrl,
                    decoration: InputDecoration(
                      labelText: isHi ? 'पूरा नाम' : 'Full Name',
                      prefixIcon: const Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _detailsCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: isHi ? 'अतिरिक्त विवरण' : 'Personal Details / Bio',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _salaryCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: isHi ? 'मासिक सैलरी (₹)' : 'Monthly Salary (₹)',
                      prefixIcon: const Icon(Icons.currency_rupee),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _expenseCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: isHi ? 'मासिक खर्च (₹)' : 'Monthly Expenses (₹)',
                      prefixIcon: const Icon(Icons.shopping_bag_outlined),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Income Sources & EMIs Section
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isHi ? 'आय के अतिरिक्त स्रोत' : 'Additional Income Sources',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      TextButton.icon(
                        onPressed: () => _addIncomeSourceDialog(isHi),
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(isHi ? 'जोड़ें' : 'Add'),
                      ),
                    ],
                  ),
                  ..._bundle.income.additionalSources.map(
                    (s) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(s.title),
                      trailing: Text(s.monthlyAmount.formatInr()),
                    ),
                  ),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${isHi ? "चल रही EMI" : "Running EMIs"} (${_bundle.expensesAndEmis.activeEmiCount})',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      TextButton.icon(
                        onPressed: () => _addEmiDialog(isHi),
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(isHi ? 'EMI जोड़ें' : 'Add EMI'),
                      ),
                    ],
                  ),
                  ..._bundle.expensesAndEmis.activeEmis.map(
                    (e) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(e.name),
                      subtitle: Text('${e.remainingMonths} ${isHi ? "महीने बाकी" : "months left"}'),
                      trailing: Text('${e.monthlyEmi.formatInr()}/mo'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Career / Job / Self Business Section
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<EmploymentType>(
                    initialValue: _bundle.career.employmentType,
                    decoration: InputDecoration(
                      labelText: isHi ? 'रोज़गार का प्रकार' : 'Employment Type',
                    ),
                    items: [
                      DropdownMenuItem(
                        value: EmploymentType.governmentJob,
                        child: Text(isHi ? 'सरकारी नौकरी (Govt Job)' : 'Government Job'),
                      ),
                      DropdownMenuItem(
                        value: EmploymentType.privateJob,
                        child: Text(isHi ? 'प्राइवेट जॉब (Private Job)' : 'Private Job'),
                      ),
                      DropdownMenuItem(
                        value: EmploymentType.selfBusiness,
                        child: Text(isHi ? 'स्वयं का व्यवसाय (Self Business)' : 'Self Business'),
                      ),
                      DropdownMenuItem(
                        value: EmploymentType.mixed,
                        child: Text(isHi ? 'जॉब + व्यवसाय दोनों' : 'Job + Business'),
                      ),
                      DropdownMenuItem(
                        value: EmploymentType.other,
                        child: Text(isHi ? 'अन्य' : 'Other'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        setState(() {
                          _bundle = _bundle.copyWith(
                            career: _bundle.career.copyWith(employmentType: v),
                          );
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _sectorCtrl,
                    decoration: InputDecoration(
                      labelText: isHi ? 'किस सेक्टर में कार्यरत हैं?' : 'Work Sector',
                    ),
                  ),
                  if (_bundle.career.employmentType == EmploymentType.governmentJob) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: _govtDeptCtrl,
                      decoration: InputDecoration(
                        labelText: isHi ? 'सरकारी विभाग' : 'Government Department',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _govtPostCtrl,
                      decoration: InputDecoration(
                        labelText: isHi ? 'पद (Designation)' : 'Designation',
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _addBusinessOrJobDialog(
                            isBusiness: false,
                            isHi: isHi,
                          ),
                          icon: const Icon(Icons.work_outline, size: 18),
                          label: Text(
                            '${isHi ? "प्राइवेट जॉब" : "Private Jobs"} (${_bundle.career.privateJobCount})',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _addBusinessOrJobDialog(
                            isBusiness: true,
                            isHi: isHi,
                          ),
                          icon: const Icon(Icons.storefront_outlined, size: 18),
                          label: Text(
                            '${isHi ? "बिज़नेस" : "Businesses"} (${_bundle.career.selfBusinessCount})',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _saving ? null : _save,
                    child: Text(isHi ? 'प्रोफाइल सहेजें' : 'Save Self Profile'),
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
