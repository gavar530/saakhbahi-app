import 'package:drift/drift.dart' show Value;
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/security/app_providers.dart';
import 'encrypted_contacts_vault.dart';

/// Reads Android phonebook contacts (READ_CONTACTS only), encrypts them into
/// the backup-isolated [EncryptedContactsVault], and promotes ONLY selected
/// contacts into `AppDatabase.persons` when the user creates a ledger account.
class ContactSyncService {
  final EncryptedContactsVault _vault;

  ContactSyncService({required EncryptedContactsVault vault}) : _vault = vault;

  /// Requests READ_CONTACTS permission and caches phonebook contacts encrypted locally.
  /// Returns `false` cleanly if permission is denied — app stays fully usable.
  Future<bool> syncDeviceContactsEncrypted() async {
    final status =
        await FlutterContacts.permissions.request(PermissionType.read);
    if (status != PermissionStatus.granted) {
      return false;
    }

    final rawContacts = await FlutterContacts.getAll(
      properties: {ContactProperty.phone, ContactProperty.email},
    );

    final cached = rawContacts
        .where((c) => (c.displayName ?? '').trim().isNotEmpty)
        .map(
          (c) => CachedPhoneContact(
            deviceContactId: c.id ?? c.displayName!,
            displayName: c.displayName!.trim(),
            primaryPhone:
                c.phones.isNotEmpty ? c.phones.first.number.trim() : null,
            email: c.emails.isNotEmpty ? c.emails.first.address.trim() : null,
          ),
        )
        .toList();

    await _vault.saveContacts(cached);
    return true;
  }

  Future<List<CachedPhoneContact>> getEncryptedContacts() =>
      _vault.loadContacts();

  /// Promotes ONE specific phone contact into `AppDatabase.persons` so they
  /// can have loans/payments recorded. Only promoted persons are included in `.sbak` backups.
  Future<int> promoteContactToLedgerPerson({
    required AppDatabase db,
    required CachedPhoneContact contact,
  }) async {
    final existing = await db.watchActivePersons().first;
    final match = existing.where((p) {
      final sameName =
          p.name.toLowerCase() == contact.displayName.toLowerCase();
      final samePhone = contact.primaryPhone != null &&
          p.phone == contact.primaryPhone;
      return samePhone || sameName;
    }).firstOrNull;

    if (match != null) return match.id;

    return db.createPerson(
      PersonsCompanion.insert(
        name: contact.displayName,
        phone: Value(contact.primaryPhone),
        email: Value(contact.email),
      ),
    );
  }
}

final encryptedContactsVaultProvider = Provider<EncryptedContactsVault>((ref) {
  return EncryptedContactsVault(
    keyManager: ref.watch(keyManagerProvider),
    crypto: ref.watch(cryptoServiceProvider),
  );
});

final contactSyncServiceProvider = Provider<ContactSyncService>((ref) {
  return ContactSyncService(vault: ref.watch(encryptedContactsVaultProvider));
});
