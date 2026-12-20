import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../dashboard/accounting_providers.dart';

/// Bilingual helper for the NEW strings in this file (no ARB changes needed).
/// Move them into your .arb files whenever you like.
class _T {
  _T(BuildContext context)
      : _hi = Localizations.localeOf(context).languageCode == 'hi';

  final bool _hi;

  String get fromContacts => _hi ? 'कॉन्टैक्ट से चुनें' : 'Pick from contacts';
  String get chooseNumber => _hi ? 'कौन सा नंबर लें?' : 'Choose a number';
  String get contactsUnavailable =>
      _hi ? 'कॉन्टैक्ट नहीं खुल सके' : "Couldn't open contacts";
  String get invalidPhone =>
      _hi ? 'सही नंबर डालें (7–15 अंक)' : 'Enter a valid number (7–15 digits)';
  String get invalidEmail => _hi ? 'सही ईमेल डालें' : 'Enter a valid email';
  String get duplicateTitle => _hi ? 'संभावित डुप्लिकेट' : 'Possible duplicate';
  String duplicateBody(String name) => _hi
      ? 'यह नंबर "$name" के पास पहले से है। फिर भी सेव करें?'
      : '"$name" already has this number. Save anyway?';
  String get saveAnyway => _hi ? 'फिर भी सेव करें' : 'Save anyway';
  String get discardTitle => _hi ? 'बदलाव छोड़ें?' : 'Discard changes?';
  String get discardBody => _hi
      ? 'आपके बिना सेव किए बदलाव मिट जाएँगे।'
      : 'Your unsaved changes will be lost.';
  String get discard => _hi ? 'छोड़ दें' : 'Discard';
  String get keepEditing => _hi ? 'संपादन जारी रखें' : 'Keep editing';
  String get saveFailed =>
      _hi ? 'सेव नहीं हो सका। फिर कोशिश करें।' : "Couldn't save. Please try again.";
  String get profileComplete => _hi ? 'प्रोफ़ाइल पूरी' : 'Profile complete';
  String get basicSection => _hi ? 'बुनियादी जानकारी' : 'Basic details';
  String get guarantor => _hi ? 'गारंटर' : 'Guarantor';
  String get witness => _hi ? 'गवाह' : 'Witness';
  String get moreDetails => _hi ? 'अतिरिक्त जानकारी' : 'More details';
}

enum _Target { person, guarantor, witness }

class _Picked {
  const _Picked(this.name, this.numbers);

  final String name;
  final List<String> numbers;
}

class AddEditPersonScreen extends ConsumerStatefulWidget {
  final Person? existing;

  const AddEditPersonScreen({super.key, this.existing});

  @override
  ConsumerState<AddEditPersonScreen> createState() =>
      _AddEditPersonScreenState();
}

class _AddEditPersonScreenState extends ConsumerState<AddEditPersonScreen> {
  static final RegExp _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _nonDigit = RegExp(r'\D');
  static final RegExp _nonPhone = RegExp(r'[^\d+]');

  final _formKey = GlobalKey<FormState>();
  final _detailsCtrl = ExpansionTileController();
  final FlutterNativeContactPicker _picker = FlutterNativeContactPicker();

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

  late final List<TextEditingController> _ctrls = <TextEditingController>[
    _nameCtrl,
    _phoneCtrl,
    _altPhoneCtrl,
    _emailCtrl,
    _addressCtrl,
    _fatherCtrl,
    _shopCtrl,
    _guarantorNameCtrl,
    _guarantorPhoneCtrl,
    _witnessNameCtrl,
    _witnessPhoneCtrl,
    _notesCtrl,
    _referenceCtrl,
  ];

  /// Keys in detailedProfileJson that this screen doesn't edit are preserved
  /// (the old code silently erased them on every save).
  Map<String, dynamic> _extraProfile = <String, dynamic>{};

  bool _consentRecorded = false;
  bool _saving = false;
  bool _dirty = false;
  bool _detailsOpen = false;
  String _initialSnapshot = '';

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

      final raw = p.detailedProfileJson;
      if (raw != null) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map) {
            _extraProfile = Map<String, dynamic>.from(decoded);
            final reference = _extraProfile['reference'];
            if (reference is String) _referenceCtrl.text = reference;
          }
        } catch (_) {
          // Corrupt JSON: ignore, user can re-enter the reference.
        }
      }

      _detailsOpen = _consentRecorded ||
          [
            _fatherCtrl,
            _shopCtrl,
            _guarantorNameCtrl,
            _guarantorPhoneCtrl,
            _witnessNameCtrl,
            _witnessPhoneCtrl,
            _notesCtrl,
            _referenceCtrl,
          ].any((c) => c.text.trim().isNotEmpty);
    }

    _initialSnapshot = _snapshot();
    for (final c in _ctrls) {
      c.addListener(_checkDirty);
    }
  }

  @override
  void dispose() {
    for (final c in _ctrls) {
      c.dispose();
    }
    super.dispose();
  }

  // ───────────────────────── helpers ─────────────────────────

  String? _opt(String s) {
    final t = s.trim();
    return t.isEmpty ? null : t;
  }

  String _snapshot() =>
      '${_ctrls.map((c) => c.text.trim()).join('\u0001')}\u0001$_consentRecorded';

  void _checkDirty() {
    final d = _snapshot() != _initialSnapshot;
    if (d != _dirty && mounted) setState(() => _dirty = d);
  }

  /// Digits only, last 10 → so "+91 98765-43210", "098765 43210" and
  /// "9876543210" are treated as the same number.
  String _phoneKey(String s) {
    final d = s.replaceAll(_nonDigit, '');
    return d.length > 10 ? d.substring(d.length - 10) : d;
  }

  String _tidy(String raw) => raw.replaceAll(_nonPhone, '');

  String? _phoneError(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return null;
    final len = s.replaceAll(_nonDigit, '').length;
    return (len < 7 || len > 15) ? _T(context).invalidPhone : null;
  }

  String? _emailError(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return null;
    return _emailRe.hasMatch(s) ? null : _T(context).invalidEmail;
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 2200),
        ),
      );
  }

  Future<bool> _confirm({
    required String title,
    required String body,
    required String confirmLabel,
    required String cancelLabel,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(cancelLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  // ───────────────────────── contact picker ─────────────────────────

  /// Opens the system contact picker. It needs NO contacts permission
  /// (the OS shows its own picker and returns only the contact the user taps),
  /// which also fits an offline / privacy-first app.
  Future<_Picked?> _readContact() async {
    try {
      final c = await _picker.selectContact();
      if (c == null) return null;
      final numbers = <String>[];
      for (final raw in (c.phoneNumbers ?? const <String>[])) {
        final n = _tidy(raw);
        if (n.isNotEmpty && !numbers.contains(n)) numbers.add(n);
      }
      return _Picked((c.fullName ?? '').trim(), numbers);
    } catch (e, st) {
      debugPrint('Contact picker failed: $e\n$st');
      if (mounted) _snack(_T(context).contactsUnavailable);
      return null;
    }
  }

  Future<String?> _chooseNumber(List<String> numbers) {
    final t = _T(context);
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  t.chooseNumber,
                  style: Theme.of(sheetContext)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            for (final n in numbers)
              ListTile(
                leading: const Icon(Icons.phone_rounded),
                title: Text(n),
                onTap: () => Navigator.of(sheetContext).pop(n),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _importContact(_Target target) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await _readContact();
    if (picked == null || !mounted) return;

    String? chosen;
    if (picked.numbers.length == 1) {
      chosen = picked.numbers.first;
    } else if (picked.numbers.length > 1) {
      chosen = await _chooseNumber(picked.numbers);
      if (chosen == null || !mounted) return; // dismissed → cancel import
    }

    HapticFeedback.mediumImpact();
    switch (target) {
      case _Target.person:
        if (picked.name.isNotEmpty) _nameCtrl.text = picked.name;
        if (chosen != null) {
          _phoneCtrl.text = chosen;
          // Spare number → alternate phone (only if that field is empty).
          final spare = picked.numbers.where((n) => n != chosen);
          if (_altPhoneCtrl.text.trim().isEmpty && spare.isNotEmpty) {
            _altPhoneCtrl.text = spare.first;
          }
        }
      case _Target.guarantor:
        if (picked.name.isNotEmpty) _guarantorNameCtrl.text = picked.name;
        if (chosen != null) _guarantorPhoneCtrl.text = chosen;
      case _Target.witness:
        if (picked.name.isNotEmpty) _witnessNameCtrl.text = picked.name;
        if (chosen != null) _witnessPhoneCtrl.text = chosen;
    }
  }

  // ───────────────────────── save / leave ─────────────────────────

  Future<bool> _confirmDuplicate() async {
    final persons = ref.read(activePersonsProvider).value;
    final key = _phoneKey(_phoneCtrl.text);
    if (persons == null || key.length < 7) return true;

    String? duplicateName;
    for (final p in persons) {
      if (p.id == widget.existing?.id) continue;
      final other = _phoneKey(p.phone ?? '');
      if (other.isNotEmpty && other == key) {
        duplicateName = p.name;
        break;
      }
    }
    if (duplicateName == null) return true;

    final t = _T(context);
    return _confirm(
      title: t.duplicateTitle,
      body: t.duplicateBody(duplicateName),
      confirmLabel: t.saveAnyway,
      cancelLabel: MaterialLocalizations.of(context).cancelButtonLabel,
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusManager.instance.primaryFocus?.unfocus();

    if (!_formKey.currentState!.validate()) {
      HapticFeedback.heavyImpact();
      // Errors inside the collapsed section would otherwise stay invisible.
      if (_phoneError(_guarantorPhoneCtrl.text) != null ||
          _phoneError(_witnessPhoneCtrl.text) != null) {
        _detailsCtrl.expand();
      }
      return;
    }

    if (!await _confirmDuplicate()) return;
    if (!mounted) return;

    setState(() => _saving = true);
    try {
      final db = await ref.read(appDatabaseProvider.future);

      final profile = Map<String, dynamic>.from(_extraProfile);
      final reference = _opt(_referenceCtrl.text);
      if (reference != null) {
        profile['reference'] = reference;
      } else {
        profile.remove('reference');
      }
      final detailedJson = profile.isEmpty ? null : jsonEncode(profile);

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

      final existing = widget.existing;
      if (existing == null) {
        await db.createPerson(companion);
      } else {
        await db.updatePerson(existing.id, companion);
      }
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      Navigator.of(context).pop();
    } catch (e, st) {
      debugPrint('Saving person failed: $e\n$st');
      if (mounted) _snack(_T(context).saveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _onBackBlocked() async {
    final t = _T(context);
    final discard = await _confirm(
      title: t.discardTitle,
      body: t.discardBody,
      confirmLabel: t.discard,
      cancelLabel: t.keepEditing,
    );
    if (discard && mounted) Navigator.of(context).pop();
  }

  // ───────────────────────── UI ─────────────────────────

  Widget _field({
    required TextEditingController controller,
    required String label,
    IconData? icon,
    TextInputType? keyboardType,
    TextCapitalization capitalization = TextCapitalization.none,
    int maxLines = 1,
    String? Function(String?)? validator,
    List<TextInputFormatter>? inputFormatters,
    TextInputAction? action,
    Widget? suffix,
    bool autocorrect = true,
  }) {
    final multiline = maxLines > 1;
    return TextFormField(
      controller: controller,
      keyboardType: multiline ? TextInputType.multiline : keyboardType,
      textCapitalization: capitalization,
      textInputAction:
          action ?? (multiline ? TextInputAction.newline : TextInputAction.next),
      maxLines: maxLines,
      autocorrect: autocorrect,
      inputFormatters: inputFormatters,
      validator: validator,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: icon == null ? null : Icon(icon),
        suffixIcon: suffix,
      ),
    );
  }

  Widget _phoneField(
    TextEditingController c,
    String label,
    IconData icon, {
    TextInputAction? action,
  }) {
    return _field(
      controller: c,
      label: label,
      icon: icon,
      keyboardType: TextInputType.phone,
      validator: _phoneError,
      autocorrect: false,
      action: action,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9+\-\s()]')),
      ],
    );
  }

  Widget _pickButton(_Target target, String label, {bool compact = false}) {
    return IconButton(
      tooltip: label,
      icon: const Icon(Icons.contacts_rounded),
      color: SaakhColors.accentTeal,
      onPressed: _saving ? null : () => _importContact(target),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = _T(context);
    final prefs = ref.watch(appPreferencesProvider);
    final lowRam = prefs.lowRamMode;
    final isEdit = widget.existing != null;
    final theme = Theme.of(context);

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _onBackBlocked();
      },
      child: GradientScaffoldBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Text(isEdit ? l10n.editPersonTitle : l10n.addPersonBtn),
          ),
          body: SafeArea(
            bottom: false,
            child: Form(
              key: _formKey,
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  AnimatedBuilder(
                    animation: Listenable.merge(_ctrls),
                    builder: (context, child) {
                      final filled = _ctrls
                          .where((c) => c.text.trim().isNotEmpty)
                          .length;
                      final total = _ctrls.length + 1; // + consent
                      final done = filled + (_consentRecorded ? 1 : 0);
                      return _ProfileHeader(
                        name: _nameCtrl.text.trim(),
                        placeholder: l10n.fullNameLabel,
                        progress: done / total,
                        progressLabel: t.profileComplete,
                        lowRamMode: lowRam,
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  GlassCard(
                    lowRamMode: lowRam,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _SectionTitle(
                          icon: Icons.person_rounded,
                          title: t.basicSection,
                          trailing: FilledButton.tonalIcon(
                            onPressed: _saving
                                ? null
                                : () => _importContact(_Target.person),
                            icon: const Icon(Icons.contacts_rounded, size: 18),
                            label: Text(t.fromContacts),
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _field(
                          controller: _nameCtrl,
                          label: '${l10n.fullNameLabel} *',
                          icon: Icons.person_outline,
                          capitalization: TextCapitalization.words,
                          autocorrect: false,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? l10n.requiredFieldError
                              : null,
                        ),
                        const SizedBox(height: 12),
                        _phoneField(
                          _phoneCtrl,
                          l10n.phoneLabel,
                          Icons.phone_outlined,
                        ),
                        const SizedBox(height: 12),
                        _phoneField(
                          _altPhoneCtrl,
                          l10n.altPhoneLabel,
                          Icons.phone_android_outlined,
                        ),
                        const SizedBox(height: 12),
                        _field(
                          controller: _emailCtrl,
                          label: l10n.emailLabel,
                          icon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          validator: _emailError,
                        ),
                        const SizedBox(height: 12),
                        _field(
                          controller: _addressCtrl,
                          label: l10n.addressLabel,
                          icon: Icons.location_on_outlined,
                          capitalization: TextCapitalization.sentences,
                          maxLines: 2,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  GlassCard(
                    lowRamMode: lowRam,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    child: Theme(
                      data: theme.copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        controller: _detailsCtrl,
                        initiallyExpanded: _detailsOpen,
                        maintainState: true, // validators keep running
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: SaakhColors.accentTeal.withAlpha(34),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(
                            Icons.badge_rounded,
                            size: 20,
                            color: SaakhColors.accentTeal,
                          ),
                        ),
                        title: Text(
                          l10n.detailedProfileTitle,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(l10n.detailedProfileSubtitle),
                        children: [
                          const SizedBox(height: 8),
                          _field(
                            controller: _fatherCtrl,
                            label: l10n.fatherSpouseLabel,
                            icon: Icons.family_restroom_rounded,
                            capitalization: TextCapitalization.words,
                            autocorrect: false,
                          ),
                          const SizedBox(height: 12),
                          _field(
                            controller: _shopCtrl,
                            label: l10n.workShopLabel,
                            icon: Icons.storefront_rounded,
                            capitalization: TextCapitalization.words,
                          ),
                          const SizedBox(height: 18),
                          _MiniHeading(
                            icon: Icons.verified_user_outlined,
                            text: t.guarantor,
                          ),
                          const SizedBox(height: 10),
                          _field(
                            controller: _guarantorNameCtrl,
                            label: l10n.guarantorNameLabel,
                            icon: Icons.person_outline,
                            capitalization: TextCapitalization.words,
                            autocorrect: false,
                            suffix: _pickButton(
                              _Target.guarantor,
                              t.fromContacts,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _phoneField(
                            _guarantorPhoneCtrl,
                            l10n.guarantorPhoneLabel,
                            Icons.phone_outlined,
                          ),
                          const SizedBox(height: 18),
                          _MiniHeading(
                            icon: Icons.visibility_outlined,
                            text: t.witness,
                          ),
                          const SizedBox(height: 10),
                          _field(
                            controller: _witnessNameCtrl,
                            label: l10n.witnessNameLabel,
                            icon: Icons.person_outline,
                            capitalization: TextCapitalization.words,
                            autocorrect: false,
                            suffix: _pickButton(
                              _Target.witness,
                              t.fromContacts,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _phoneField(
                            _witnessPhoneCtrl,
                            l10n.witnessPhoneLabel,
                            Icons.phone_outlined,
                          ),
                          const SizedBox(height: 18),
                          _MiniHeading(
                            icon: Icons.notes_rounded,
                            text: t.moreDetails,
                          ),
                          const SizedBox(height: 10),
                          _field(
                            controller: _referenceCtrl,
                            label: l10n.additionalReferenceLabel,
                            icon: Icons.link_rounded,
                          ),
                          const SizedBox(height: 12),
                          _field(
                            controller: _notesCtrl,
                            label: l10n.privateNotesLabel,
                            icon: Icons.lock_outline_rounded,
                            capitalization: TextCapitalization.sentences,
                            maxLines: 3,
                          ),
                          const SizedBox(height: 8),
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: _consentRecorded,
                            onChanged: (v) {
                              setState(() => _consentRecorded = v ?? false);
                              _checkDirty();
                            },
                            title: Text(
                              l10n.idConsentLabel,
                              style: theme.textTheme.bodySmall,
                            ),
                            controlAffinity: ListTileControlAffinity.leading,
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Sticky save bar: always reachable, rides above the keyboard.
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: _saving
                      ? const SizedBox(
                          key: ValueKey('saving'),
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : Text(l10n.saveBtn, key: const ValueKey('save')),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Components ─────────────────────────

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.name,
    required this.placeholder,
    required this.progress,
    required this.progressLabel,
    required this.lowRamMode,
  });

  final String name;
  final String placeholder;
  final double progress;
  final String progressLabel;
  final bool lowRamMode;

  @override
  Widget build(BuildContext context) {
    final hasName = name.isNotEmpty;
    final initial = hasName
        ? String.fromCharCode(name.runes.first).toUpperCase()
        : null;
    final percent = (progress * 100).round();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F766E), Color(0xFF2563EB), Color(0xFF7C3AED)],
        ),
        boxShadow: lowRamMode
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF2563EB).withAlpha(70),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withAlpha(40),
              border: Border.all(color: Colors.white.withAlpha(90), width: 1.5),
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (child, anim) =>
                  ScaleTransition(scale: anim, child: child),
              child: initial == null
                  ? const Icon(
                      Icons.person_rounded,
                      key: ValueKey('icon'),
                      color: Colors.white,
                      size: 30,
                    )
                  : Text(
                      initial,
                      key: ValueKey<String>(initial),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasName ? name : placeholder,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withAlpha(hasName ? 255 : 170),
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: progress),
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, child) => LinearProgressIndicator(
                      value: v,
                      minHeight: 6,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$progressLabel • $percent%',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title, this.trailing});

  final IconData icon;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final accent = SaakhColors.accentTeal;
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: accent.withAlpha(34),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, size: 20, color: accent),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _MiniHeading extends StatelessWidget {
  const _MiniHeading({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 16, color: SaakhColors.accentTeal),
        const SizedBox(width: 6),
        Text(
          text.toUpperCase(),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
            color: cs.onSurface.withAlpha(170),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Divider(height: 1, color: cs.onSurface.withAlpha(30)),
        ),
      ],
    );
  }
}
