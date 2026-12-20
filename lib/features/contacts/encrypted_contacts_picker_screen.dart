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

String _t(bool hi, String h, String e) => hi ? h : e;

/// Last 10 digits only → "+91 98765-43210" and "9876543210" match.
String _digits(String? s) {
  final d = (s ?? '').replaceAll(RegExp(r'\D'), '');
  return d.length > 10 ? d.substring(d.length - 10) : d;
}

enum _Filter { all, ledger, phoneOnly }

class EncryptedContactsPickerScreen extends ConsumerStatefulWidget {
  const EncryptedContactsPickerScreen({super.key});

  @override
  ConsumerState<EncryptedContactsPickerScreen> createState() =>
      _EncryptedContactsPickerScreenState();
}

class _EncryptedContactsPickerScreenState
    extends ConsumerState<EncryptedContactsPickerScreen> {
  final _searchCtrl = TextEditingController();
  List<CachedPhoneContact> _contacts = [];
  String _query = '';
  _Filter _filter = _Filter.all;
  bool _syncing = false;
  bool _loaded = false;
  String? _openingKey;

  @override
  void initState() {
    super.initState();
    _loadCached();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _key(CachedPhoneContact c) => '${c.displayName}|${c.primaryPhone}';

  Future<void> _loadCached() async {
    final list =
        await ref.read(contactSyncServiceProvider).getEncryptedContacts();
    final sorted = [...list]..sort((a, b) =>
        a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));
    if (mounted) {
      setState(() {
        _contacts = sorted;
        _loaded = true;
      });
    }
  }

  Future<void> _syncNow(bool isHi) async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final ok = await ref
          .read(contactSyncServiceProvider)
          .syncDeviceContactsEncrypted();
      await _loadCached();
      if (!ok && mounted) _snack(_t(
        isHi,
        'कॉन्टैक्ट परमिशन नहीं मिली — आप मैन्युअल प्रोफाइल बना सकते हैं।',
        'Contacts permission not granted — you can still add profiles manually.',
      ));
    } catch (e) {
      _snack(e.toString());
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _openOrCreate(CachedPhoneContact c, bool isHi) async {
    if (_openingKey != null) return;
    setState(() => _openingKey = _key(c));
    try {
      final db = await ref.read(appDatabaseProvider.future);
      final personId = await ref
          .read(contactSyncServiceProvider)
          .promoteContactToLedgerPerson(db: db, contact: c);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PersonDetailScreen(personId: personId),
        ),
      );
    } catch (e) {
      _snack(e.toString());
    } finally {
      if (mounted) setState(() => _openingKey = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final isHi = prefs.locale.languageCode == 'hi';
    final persons = ref.watch(activePersonsProvider).value ?? const [];

    final ledgerPhones = persons
        .map((p) => _digits(p.phone))
        .where((d) => d.length >= 7)
        .toSet();
    final ledgerNames = persons.map((p) => p.name.trim().toLowerCase()).toSet();

    bool inLedger(CachedPhoneContact c) {
      final d = _digits(c.primaryPhone);
      return ledgerNames.contains(c.displayName.trim().toLowerCase()) ||
          (d.length >= 7 && ledgerPhones.contains(d));
    }

    final qDigits = _digits(_query);
    final ledgerCount = _contacts.where(inLedger).length;

    final filtered = _contacts.where((c) {
      final linked = inLedger(c);
      if (_filter == _Filter.ledger && !linked) return false;
      if (_filter == _Filter.phoneOnly && linked) return false;
      if (_query.isEmpty) return true;
      return c.displayName.toLowerCase().contains(_query) ||
          (qDigits.length >= 3 && _digits(c.primaryPhone).contains(qDigits)) ||
          (c.primaryPhone?.toLowerCase().contains(_query) ?? false);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(_t(isHi, 'एन्क्रिप्टेड फोन कॉन्टैक्ट्स', 'Encrypted Phone Contacts')),
        actions: [
          _syncing
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                )
              : IconButton(
                  tooltip: _t(isHi, 'कॉन्टैक्ट्स सिंक करें', 'Sync Phone Contacts'),
                  icon: const Icon(Icons.sync_rounded),
                  onPressed: () => _syncNow(isHi),
                ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const AddEditPersonScreen()),
        ),
        icon: const Icon(Icons.person_add_alt_1),
        label: Text(_t(isHi, 'अलग प्रोफाइल बनाएँ', 'Manual Profile')),
      ),
      body: GradientScaffoldBackground(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
              child: GlassCard(
                lowRamMode: prefs.lowRamMode,
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(Icons.lock_outline,
                        size: 20, color: SaakhColors.accentTeal),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _t(
                          isHi,
                          'सुरक्षा नियम: सभी फोन कॉन्टैक्ट्स केवल आपके फोन पर AES-256-GCM से एन्क्रिप्टेड रहते हैं। केवल उन्हीं लोगों के खाते बैकअप में जाते हैं जिनका लेन-देन/प्रोफाइल बनाया गया है।',
                          'Privacy Rule: Phone contacts stay AES-256-GCM encrypted on-device only and are NEVER included in backups or shares. Only contacts with an active ledger profile are backed up.',
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: _t(isHi, 'नाम या नंबर खोजें...', 'Search name or phone...'),
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  for (final f in _Filter.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        selected: _filter == f,
                        onSelected: (_) => setState(() => _filter = f),
                        label: Text(switch (f) {
                          _Filter.all => _t(isHi, 'सभी (${_contacts.length})',
                              'All (${_contacts.length})'),
                          _Filter.ledger => _t(isHi, 'खाता सक्रिय ($ledgerCount)',
                              'In Ledger ($ledgerCount)'),
                          _Filter.phoneOnly => _t(
                              isHi,
                              'केवल फोन (${_contacts.length - ledgerCount})',
                              'Phone Only (${_contacts.length - ledgerCount})'),
                        }),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _syncNow(isHi),
                child: filtered.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          const SizedBox(height: 80),
                          Center(
                            child: !_loaded
                                ? const CircularProgressIndicator()
                                : _contacts.isEmpty
                                    ? ElevatedButton.icon(
                                        onPressed: _syncing ? null : () => _syncNow(isHi),
                                        icon: const Icon(Icons.contacts_outlined),
                                        label: Text(_t(isHi, 'फोन कॉन्टैक्ट्स लोड करें',
                                            'Import Encrypted Contacts')),
                                      )
                                    : Text(_t(isHi, 'कोई परिणाम नहीं मिला',
                                        'No matching contacts')),
                          ),
                        ],
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 90),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final c = filtered[idx];
                          final linked = inLedger(c);
                          final opening = _openingKey == _key(c);
                          final name = c.displayName.trim();

                          return GlassCard(
                            lowRamMode: prefs.lowRamMode,
                            padding: const EdgeInsets.all(12),
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              onTap: opening ? null : () => _openOrCreate(c, isHi),
                              leading: CircleAvatar(
                                backgroundColor: linked
                                    ? SaakhColors.accentTeal.withValues(alpha: 0.2)
                                    : null,
                                child: Text(name.isEmpty
                                    ? '?'
                                    : name.characters.first.toUpperCase()),
                              ),
                              title: Text(
                                c.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if ((c.primaryPhone ?? '').isNotEmpty)
                                    Text(c.primaryPhone!),
                                  Text(
                                    linked
                                        ? _t(isHi, 'खाता सक्रिय • बैकअप में शामिल',
                                            'Ledger Active • In Backup')
                                        : _t(isHi, 'केवल फोन कॉन्टैक्ट • बैकअप से बाहर',
                                            'Phone Only • Excluded from Backup'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: linked ? SaakhColors.accentTeal : null,
                                    ),
                                  ),
                                ],
                              ),
                              trailing: opening
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(strokeWidth: 2))
                                  : FilledButton.tonal(
                                      onPressed: () => _openOrCreate(c, isHi),
                                      child: Text(linked
                                          ? _t(isHi, 'खाता खोलें', 'Open')
                                          : _t(isHi, 'प्रोफाइल बनाएँ', 'Create')),
                                    ),
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
