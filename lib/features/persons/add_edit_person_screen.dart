import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/security/app_providers.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';

class AddEditPersonScreen extends ConsumerStatefulWidget {
  final Person? existing;

  const AddEditPersonScreen({super.key, this.existing});

  @override
  ConsumerState<AddEditPersonScreen> createState() =>
      _AddEditPersonScreenState();
}

class _AddEditPersonScreenState extends ConsumerState<AddEditPersonScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _altPhoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _fatherCtrl = TextEditingController();
  final _shopCtrl = TextEditingController();
  final _guarantorNameCtrl = TextEditingController();
  final _guarantorPhoneCtrl = TextEditingController();
  final _witnessNameCtrl = TextEditingController();
  final _witnessPhoneCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _referenceCtrl = TextEditingController();
  bool _consentRecorded = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    if (p != null) {
      _nameCtrl.text = p.name;
      _phoneCtrl.text = p.phone ?? '';
      _altPhoneCtrl.text = p.altPhone ?? '';
      _emailCtrl.text = p.email ?? '';
      _addressCtrl.text = p.address ?? '';
      _fatherCtrl.text = p.fatherOrSpouseName ?? '';
      _shopCtrl.text = p.workOrShopName ?? '';
      _guarantorNameCtrl.text = p.guarantorName ?? '';
      _guarantorPhoneCtrl.text = p.guarantorPhone ?? '';
      _witnessNameCtrl.text = p.witnessName ?? '';
      _witnessPhoneCtrl.text = p.witnessPhone ?? '';
      _notesCtrl.text = p.privateNotes ?? '';
      _consentRecorded = p.idConsentRecorded;
      if (p.detailedProfileJson != null) {
        try {
          final map = jsonDecode(p.detailedProfileJson!) as Map<String, dynamic>;
          _referenceCtrl.text = (map['reference'] as String?) ?? '';
        } catch (_) {}
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _altPhoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _fatherCtrl.dispose();
    _shopCtrl.dispose();
    _guarantorNameCtrl.dispose();
    _guarantorPhoneCtrl.dispose();
    _witnessNameCtrl.dispose();
    _witnessPhoneCtrl.dispose();
    _notesCtrl.dispose();
    _referenceCtrl.dispose();
    super.dispose();
  }

  String? _opt(String s) {
    final t = s.trim();
    return t.isEmpty ? null : t;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final db = await ref.read(appDatabaseProvider.future);
      final detailedJson = _opt(_referenceCtrl.text) != null
          ? jsonEncode({'reference': _referenceCtrl.text.trim()})
          : null;

      final companion = PersonsCompanion(
        name: Value(_nameCtrl.text.trim()),
        phone: Value(_opt(_phoneCtrl.text)),
        altPhone: Value(_opt(_altPhoneCtrl.text)),
        email: Value(_opt(_emailCtrl.text)),
        address: Value(_opt(_addressCtrl.text)),
        fatherOrSpouseName: Value(_opt(_fatherCtrl.text)),
        workOrShopName: Value(_opt(_shopCtrl.text)),
        guarantorName: Value(_opt(_guarantorNameCtrl.text)),
        guarantorPhone: Value(_opt(_guarantorPhoneCtrl.text)),
        witnessName: Value(_opt(_witnessNameCtrl.text)),
        witnessPhone: Value(_opt(_witnessPhoneCtrl.text)),
        privateNotes: Value(_opt(_notesCtrl.text)),
        detailedProfileJson: Value(detailedJson),
        idConsentRecorded: Value(_consentRecorded),
      );

      if (widget.existing == null) {
        await db.createPerson(companion);
      } else {
        await db.updatePerson(widget.existing!.id, companion);
      }
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing == null ? l10n.addPersonBtn : l10n.editPersonTitle,
        ),
      ),
      body: GradientScaffoldBackground(
        child: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                GlassCard(
                  lowRamMode: prefs.lowRamMode,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _nameCtrl,
                        decoration: InputDecoration(
                          labelText: '${l10n.fullNameLabel} *',
                          prefixIcon: const Icon(Icons.person_outline),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? l10n.requiredFieldError
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: l10n.phoneLabel,
                          prefixIcon: const Icon(Icons.phone_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _altPhoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: l10n.altPhoneLabel,
                          prefixIcon: const Icon(Icons.phone_android_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: l10n.emailLabel,
                          prefixIcon: const Icon(Icons.email_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _addressCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText: l10n.addressLabel,
                          prefixIcon: const Icon(Icons.location_on_outlined),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                GlassCard(
                  lowRamMode: prefs.lowRamMode,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(
                      l10n.detailedProfileTitle,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(l10n.detailedProfileSubtitle),
                    children: [
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _fatherCtrl,
                        decoration: InputDecoration(
                          labelText: l10n.fatherSpouseLabel,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _shopCtrl,
                        decoration: InputDecoration(
                          labelText: l10n.workShopLabel,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _guarantorNameCtrl,
                        decoration: InputDecoration(
                          labelText: l10n.guarantorNameLabel,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _guarantorPhoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: l10n.guarantorPhoneLabel,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _witnessNameCtrl,
                        decoration: InputDecoration(
                          labelText: l10n.witnessNameLabel,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _witnessPhoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: l10n.witnessPhoneLabel,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _referenceCtrl,
                        decoration: InputDecoration(
                          labelText: l10n.additionalReferenceLabel,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _notesCtrl,
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText: l10n.privateNotesLabel,
                        ),
                      ),
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _consentRecorded,
                        onChanged: (v) =>
                            setState(() => _consentRecorded = v ?? false),
                        title: Text(
                          l10n.idConsentLabel,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                      const SizedBox(height: 8),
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
          ),
        ),
      ),
    );
  }
}
