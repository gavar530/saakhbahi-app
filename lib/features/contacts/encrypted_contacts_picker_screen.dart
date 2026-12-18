import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../services/contacts/contact_sync_service.dart';
import '../../services/contacts/encrypted_contacts_vault.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../dashboard/accounting_providers.dart';
import '../persons/add_edit_person_screen.dart';
import '../persons/person_detail_screen.dart';

class EncryptedContactsPickerScreen extends ConsumerStatefulWidget {
  const EncryptedContactsPickerScreen({super.key});

  @override
  ConsumerState<EncryptedContactsPickerScreen> createState() =>
      _EncryptedContactsPickerScreenState();
}

class _EncryptedContactsPickerScreenState
    extends ConsumerState<EncryptedContactsPickerScreen> {
  List<CachedPhoneContact> _contacts = [];
  String _query = '';
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _loadCached();
  }

  Future<void> _loadCached() async {
    final list =
        await ref.read(contactSyncServiceProvider).getEncryptedContacts();
    if (mounted) setState(() => _contacts = list);
  }

  Future<void> _syncNow(bool isHi) async {
    setState(() => _syncing = true);
    try {
      final ok = await ref
          .read(contactSyncServiceProvider)
          .syncDeviceContactsEncrypted();
      await _loadCached();
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isHi
                  ? 'कॉन्टैक्ट परमिशन नहीं मिली — आप मैन्युअल प्रोफाइल बना सकते हैं।'
                  : 'Contacts permission not granted — you can still add profiles manually.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final isHi = prefs.locale.languageCode == 'hi';
    final ledgerPersons = ref.watch(activePersonsProvider).value ?? const [];
    final ledgerPhones = ledgerPersons
        .map((p) => p.phone?.trim())
        .whereType<String>()
        .toSet();
    final ledgerNames = ledgerPersons.map((p) => p.name.toLowerCase()).toSet();

    final filtered = _query.isEmpty
        ? _contacts
        : _contacts.where((c) {
            return c.displayName.toLowerCase().contains(_query) ||
                (c.primaryPhone?.toLowerCase().contains(_query) ?? false);
          }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(isHi ? 'एन्क्रिप्टेड फोन कॉन्टैक्ट्स' : 'Encrypted Phone Contacts'),
        actions: [
          IconButton(
            tooltip: isHi ? 'कॉन्टैक्ट्स सिंक करें' : 'Sync Phone Contacts',
            icon: const Icon(Icons.sync_rounded),
            onPressed: _syncing ? null : () => _syncNow(isHi),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const AddEditPersonScreen(),
            ),
          );
        },
        icon: const Icon(Icons.person_add_alt_1),
        label: Text(isHi ? 'अलग प्रोफाइल बनाएँ' : 'Manual Profile'),
      ),
      body: GradientScaffoldBackground(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: GlassCard(
                lowRamMode: prefs.lowRamMode,
                padding: const EdgeInsets.all(12),
                child: Text(
                  isHi
                      ? 'सुरक्षा नियम: सभी फोन कॉन्टैक्ट्स केवल आपके फोन पर AES-256-GCM से एन्क्रिप्टेड रहते हैं। केवल उन्हीं लोगों के खाते बैकअप में जाते हैं जिनका लेन-देन/प्रोफाइल बनाया गया है।'
                      : 'Privacy Rule: Phone contacts stay AES-256-GCM encrypted on-device only and are NEVER included in backups or shares. Only contacts with an active ledger profile are backed up.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: TextField(
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: isHi ? 'नाम या नंबर खोजें...' : 'Search name or phone...',
                  prefixIcon: const Icon(Icons.search),
                ),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: ElevatedButton.icon(
                        onPressed: _syncing ? null : () => _syncNow(isHi),
                        icon: const Icon(Icons.contacts_outlined),
                        label: Text(
                          isHi ? 'फोन कॉन्टैक्ट्स लोड करें' : 'Import Encrypted Contacts',
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 90),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final c = filtered[idx];
                        final inLedger = ledgerNames
                                .contains(c.displayName.toLowerCase()) ||
                            (c.primaryPhone != null &&
                                ledgerPhones.contains(c.primaryPhone!.trim()));

                        return GlassCard(
                          lowRamMode: prefs.lowRamMode,
                          padding: const EdgeInsets.all(12),
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              c.displayName,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              '${c.primaryPhone ?? ""}\n${inLedger ? (isHi ? "खाता सक्रिय • बैकअप में शामिल" : "Ledger Active • In Backup") : (isHi ? "केवल फोन कॉन्टैक्ट • बैकअप से बाहर" : "Phone Only • Excluded from Backup")}',
                            ),
                            trailing: FilledButton.tonal(
                              onPressed: () async {
                                final db =
                                    await ref.read(appDatabaseProvider.future);
                                final personId = await ref
                                    .read(contactSyncServiceProvider)
                                    .promoteContactToLedgerPerson(
                                      db: db,
                                      contact: c,
                                    );
                                if (!context.mounted) return;
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        PersonDetailScreen(personId: personId),
                                  ),
                                );
                              },
                              child: Text(
                                inLedger
                                    ? (isHi ? 'खाता खोलें' : 'Open')
                                    : (isHi ? 'प्रोफाइल बनाएँ' : 'Create'),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
