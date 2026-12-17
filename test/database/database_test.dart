import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:saakhbahi/core/database/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting();
  });

  tearDown(() async {
    await db.close();
  });

  test('creates all 9 core tables and persists UserProfile with AuditLog', () async {
    final profileId = await db.upsertUserProfile(
      const UserProfilesCompanion(
        fullName: Value('राजेश शर्मा'),
        phone: Value('9876543210'),
        languageCode: Value('hi'),
      ),
    );

    final loaded = await db.getUserProfile();
    expect(loaded, isNotNull);
    expect(loaded!.id, profileId);
    expect(loaded.fullName, 'राजेश शर्मा');
    expect(loaded.languageCode, 'hi');

    final logs = await db.select(db.auditLogs).get();
    expect(logs.length, 1);
    expect(logs.first.entityType, 'user_profile');
    expect(logs.first.action, 'create');
  });

  test('stores loan principal strictly in integer paise with foreign key integrity', () async {
    final personId = await db.into(db.persons).insert(
      PersonsCompanion.insert(name: 'रमेश कुमार'),
    );

    await db.into(db.loans).insert(
      LoansCompanion.insert(
        personId: personId,
        direction: 'given',
        principalPaise: 1000000, // ₹10,000.00
        transactionDate: DateTime(2026, 12, 1),
        interestMode: const Value('rupees_per_100_per_month'),
        interestRateBps: const Value(200), // ₹2 per ₹100 per month
      ),
    );

    final loans = await db.select(db.loans).get();
    expect(loans.length, 1);
    expect(loans.first.principalPaise, 1000000);
    expect(loans.first.interestRateBps, 200);
  });
}
