import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saakhbahi/core/money/money.dart';
import 'package:saakhbahi/core/security/crypto_service.dart';
import 'package:saakhbahi/core/security/key_manager.dart';
import 'package:saakhbahi/core/security/secure_kv_store.dart';
import 'package:saakhbahi/features/self_profile/data/self_profile_vault_repository.dart';
import 'package:saakhbahi/features/self_profile/models/career_and_business_profile.dart';
import 'package:saakhbahi/features/self_profile/models/expense_and_emi_profile.dart';
import 'package:saakhbahi/features/self_profile/models/income_profile.dart';
import 'package:saakhbahi/features/self_profile/models/self_profile_bundle.dart';
import 'package:saakhbahi/features/self_profile/models/self_profile_identity.dart';

class _MemStore implements SecureKvStore {
  final Map<String, String> _m = {};
  @override
  Future<void> delete(String key) async => _m.remove(key);
  @override
  Future<String?> read(String key) async => _m[key];
  @override
  Future<void> write(String key, String value) async => _m[key] = value;
}

void main() {
  test('saves and loads encrypted SelfProfileBundle with income, EMIs, and multiple businesses', () async {
    final tmpDir = await Directory.systemTemp.createTemp('saakhbahi_sp_test_');
    addTearDown(() => tmpDir.delete(recursive: true));

    final repo = SelfProfileVaultRepository(
      keyManager: KeyManager(store: _MemStore(), pinParams: Argon2Params.fastTest),
      dirProvider: () async => tmpDir,
    );

    final bundle = SelfProfileBundle(
      identity: const SelfProfileIdentity(fullName: 'अमित कुमार'),
      income: IncomeProfile(
        monthlySalary: Money.fromRupees(60000),
        additionalSources: [
          IncomeSourceItem(
            id: '1',
            title: 'Shop Rent',
            category: 'rent',
            monthlyAmount: Money.fromRupees(15000),
          ),
        ],
      ),
      expensesAndEmis: ExpenseAndEmiProfile(
        monthlyLivingExpenses: Money.fromRupees(25000),
        activeEmis: [
          EmiEntry(
            id: 'e1',
            name: 'Home Loan',
            monthlyEmi: Money.fromRupees(18000),
            remainingMonths: 48,
          ),
        ],
      ),
      career: CareerAndBusinessProfile(
        employmentType: EmploymentType.mixed,
        primarySector: 'IT & Retail',
        privateJobs: [
          PrivateJobEntry(
            id: 'j1',
            companyName: 'TechCorp',
            roleTitle: 'Engineer',
            sector: 'IT',
            monthlySalary: Money.fromRupees(60000),
          ),
        ],
        selfBusinesses: [
          SelfBusinessEntry(
            id: 'b1',
            businessName: 'Amit Electronics',
            sector: 'Retail',
            estimatedMonthlyNetIncome: Money.fromRupees(15000),
          ),
        ],
      ),
      updatedAt: DateTime(2026, 12, 18),
    );

    expect(bundle.income.totalMonthlyIncome, Money.fromRupees(75000));
    expect(bundle.expensesAndEmis.totalMonthlyOutflow, Money.fromRupees(43000));
    expect(bundle.netMonthlySavings, Money.fromRupees(32000));

    await repo.save(bundle);

    // Ensure disk file is AES-256-GCM encrypted (no plaintext name)
    final diskBytes = await File('${tmpDir.path}/self_profile_v2.sbp').readAsBytes();
    expect(utf8.decode(diskBytes, allowMalformed: true), isNot(contains('अमित कुमार')));

    final loaded = await repo.load();
    expect(loaded.identity.fullName, 'अमित कुमार');
    expect(loaded.career.privateJobCount, 1);
    expect(loaded.career.selfBusinessCount, 1);
    expect(loaded.expensesAndEmis.activeEmiCount, 1);
  });
}
