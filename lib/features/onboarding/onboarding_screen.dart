import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 0;
  bool _saving = false;

  // Optional Profile controllers
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();

  // Security & Lock controllers
  final _pinCtrl = TextEditingController();
  final _confirmPinCtrl = TextEditingController();
  bool _biometricAvailable = false;
  bool _enableBiometric = false;
  int _autoLockSeconds = 60;
  bool _blockScreenshots = true;
  String? _pinError;

  // Backup password controllers
  final _backupPassCtrl = TextEditingController();
  final _confirmBackupPassCtrl = TextEditingController();
  bool _backupWarningAck = false;
  String? _backupError;

  @override
  void initState() {
    super.initState();
    _checkBiometrics();
  }

  Future<void> _checkBiometrics() async {
    final available = await ref.read(biometricServiceProvider).isAvailable();
    if (mounted) {
      setState(() {
        _biometricAvailable = available;
      });
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _pinCtrl.dispose();
    _confirmPinCtrl.dispose();
    _backupPassCtrl.dispose();
    _confirmBackupPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding({required bool skipBackupPassword}) async {
    final l10n = AppLocalizations.of(context);
    if (!skipBackupPassword) {
      final pass = _backupPassCtrl.text;
      final confirm = _confirmBackupPassCtrl.text;
      if (pass.length < 8) {
        setState(() => _backupError = l10n.backupPasswordTooShort);
        return;
      }
      if (pass != confirm) {
        setState(() => _backupError = l10n.backupPasswordMismatch);
        return;
      }
      if (!_backupWarningAck) {
        setState(() => _backupError = l10n.backupPasswordWarning);
        return;
      }
    }

    setState(() {
      _saving = true;
      _backupError = null;
    });

    try {
      final km = ref.read(keyManagerProvider);
      final prefsNotifier = ref.read(appPreferencesProvider.notifier);

      // 1. Persist PIN & security settings in Android Keystore
      await km.setPin(_pinCtrl.text.trim());
      await prefsNotifier.setBiometricEnabled(_enableBiometric && _biometricAvailable);
      await prefsNotifier.setAutoLockSeconds(_autoLockSeconds);
      await prefsNotifier.setScreenshotBlocked(_blockScreenshots);

      if (!skipBackupPassword) {
        await km.setBackupPasswordVerifier(_backupPassCtrl.text);
      }

      // 2. Persist optional user profile in encrypted Drift DB
      final db = await ref.read(appDatabaseProvider.future);
      final localeCode = ref.read(appPreferencesProvider).locale.languageCode;
      await db.upsertUserProfile(
        UserProfilesCompanion(
          fullName: Value(_trimOrNull(_nameCtrl.text)),
          phone: Value(_trimOrNull(_phoneCtrl.text)),
          email: Value(_trimOrNull(_emailCtrl.text)),
          address: Value(_trimOrNull(_addressCtrl.text)),
          languageCode: Value(localeCode),
        ),
      );

      // 3. Complete onboarding & unlock app
      await ref.read(appGateProvider.notifier).completeOnboarding();
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  String? _trimOrNull(String value) {
    final t = value.trim();
    return t.isEmpty ? null : t;
  }

  void _validatePinAndNext() {
    final l10n = AppLocalizations.of(context);
    final pin = _pinCtrl.text.trim();
    final confirm = _confirmPinCtrl.text.trim();
    if (!RegExp(r'^\d{4,6}$').hasMatch(pin)) {
      setState(() => _pinError = l10n.pinTooShortError);
      return;
    }
    if (pin != confirm) {
      setState(() => _pinError = l10n.pinMismatchError);
      return;
    }
    setState(() {
      _pinError = null;
      _step = 3;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);

    return Scaffold(
      body: GradientScaffoldBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Step progress bar
                Row(
                  children: List.generate(4, (idx) {
                    final active = idx <= _step;
                    return Expanded(
                      child: Container(
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          color: active
                              ? SaakhColors.accentTeal
                              : Colors.white.withValues(alpha: 0.2),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: SingleChildScrollView(
                    child: switch (_step) {
                      0 => _buildLanguageStep(l10n, prefs),
                      1 => _buildProfileStep(l10n, prefs),
                      2 => _buildSecurityStep(l10n, prefs),
                      _ => _buildBackupPasswordStep(l10n, prefs),
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLanguageStep(AppLocalizations l10n, AppPreferencesState prefs) {
    final isHindi = prefs.locale.languageCode == 'hi';
    return GlassCard(
      lowRamMode: prefs.lowRamMode,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.account_balance_wallet_rounded,
              size: 52, color: SaakhColors.accentTeal),
          const SizedBox(height: 16),
          Text(
            l10n.onboardingWelcomeTitle,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          Text(
            l10n.onboardingWelcomeSubtitle,
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Text(
            l10n.chooseLanguage,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          _LanguageOptionTile(
            label: l10n.hindiLabel,
            selected: isHindi,
            onTap: () => ref
                .read(appPreferencesProvider.notifier)
                .setLocale(const Locale('hi')),
          ),
          const SizedBox(height: 10),
          _LanguageOptionTile(
            label: l10n.englishLabel,
            selected: !isHindi,
            onTap: () => ref
                .read(appPreferencesProvider.notifier)
                .setLocale(const Locale('en')),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: SaakhColors.accentTeal.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified_user_outlined,
                    size: 20, color: SaakhColors.accentTeal),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.encryptedOfflineBadge,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => setState(() => _step = 1),
            child: Text(l10n.continueBtn),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileStep(AppLocalizations l10n, AppPreferencesState prefs) {
    return GlassCard(
      lowRamMode: prefs.lowRamMode,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.profileStepTitle,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(l10n.profileStepSubtitle),
          const SizedBox(height: 20),
          TextField(
            controller: _nameCtrl,
            decoration: InputDecoration(
              labelText: l10n.fullNameLabel,
              prefixIcon: const Icon(Icons.person_outline),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: l10n.phoneLabel,
              prefixIcon: const Icon(Icons.phone_outlined),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: l10n.emailLabel,
              prefixIcon: const Icon(Icons.email_outlined),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _addressCtrl,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: l10n.addressLabel,
              prefixIcon: const Icon(Icons.location_on_outlined),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => setState(() => _step = 2),
            child: Text(l10n.continueBtn),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: () => setState(() => _step = 0),
                child: Text(l10n.backBtn),
              ),
              TextButton(
                onPressed: () {
                  _nameCtrl.clear();
                  _phoneCtrl.clear();
                  _emailCtrl.clear();
                  _addressCtrl.clear();
                  setState(() => _step = 2);
                },
                child: Text(l10n.skipBtn),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityStep(AppLocalizations l10n, AppPreferencesState prefs) {
    return GlassCard(
      lowRamMode: prefs.lowRamMode,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.securityStepTitle,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(l10n.securityStepSubtitle),
          const SizedBox(height: 18),
          TextField(
            controller: _pinCtrl,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 6,
            decoration: InputDecoration(
              labelText: l10n.enterPinLabel,
              prefixIcon: const Icon(Icons.lock_outline),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _confirmPinCtrl,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 6,
            decoration: InputDecoration(
              labelText: l10n.confirmPinLabel,
              prefixIcon: const Icon(Icons.lock_reset),
            ),
          ),
          if (_pinError != null) ...[
            const SizedBox(height: 8),
            Text(
              _pinError!,
              style: const TextStyle(color: SaakhColors.dangerRed),
            ),
          ],
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.enableBiometricLabel),
            subtitle: _biometricAvailable ? null : Text(l10n.biometricUnavailable),
            value: _enableBiometric && _biometricAvailable,
            onChanged: _biometricAvailable
                ? (v) => setState(() => _enableBiometric = v)
                : null,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.blockScreenshotsLabel),
            value: _blockScreenshots,
            onChanged: (v) => setState(() => _blockScreenshots = v),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            initialValue: _autoLockSeconds,
            decoration: InputDecoration(labelText: l10n.autoLockLabel),
            items: [
              DropdownMenuItem(value: 0, child: Text(l10n.autoLockImmediate)),
              DropdownMenuItem(value: 30, child: Text(l10n.autoLock30s)),
              DropdownMenuItem(value: 60, child: Text(l10n.autoLock1m)),
              DropdownMenuItem(value: 300, child: Text(l10n.autoLock5m)),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _autoLockSeconds = v);
            },
          ),
          const SizedBox(height: 22),
          ElevatedButton(
            onPressed: _validatePinAndNext,
            child: Text(l10n.continueBtn),
          ),
          TextButton(
            onPressed: () => setState(() => _step = 1),
            child: Text(l10n.backBtn),
          ),
        ],
      ),
    );
  }

  Widget _buildBackupPasswordStep(
      AppLocalizations l10n, AppPreferencesState prefs) {
    return GlassCard(
      lowRamMode: prefs.lowRamMode,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.backupPasswordStepTitle,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(l10n.backupPasswordStepSubtitle),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: SaakhColors.giveOrange.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: SaakhColors.giveOrange.withValues(alpha: 0.6),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.warning_amber_rounded,
                    color: SaakhColors.giveOrange),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.backupPasswordWarning,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _backupPassCtrl,
            obscureText: true,
            decoration: InputDecoration(
              labelText: l10n.backupPasswordLabel,
              prefixIcon: const Icon(Icons.key_outlined),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _confirmBackupPassCtrl,
            obscureText: true,
            decoration: InputDecoration(
              labelText: l10n.confirmBackupPasswordLabel,
              prefixIcon: const Icon(Icons.key_rounded),
            ),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _backupWarningAck,
            onChanged: (v) => setState(() => _backupWarningAck = v ?? false),
            title: Text(
              l10n.backupPasswordAck,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          if (_backupError != null) ...[
            const SizedBox(height: 6),
            Text(
              _backupError!,
              style: const TextStyle(color: SaakhColors.dangerRed),
            ),
          ],
          const SizedBox(height: 18),
          ElevatedButton(
            onPressed:
                _saving ? null : () => _finishOnboarding(skipBackupPassword: false),
            child: _saving
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : Text(l10n.finishBtn),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: _saving ? null : () => setState(() => _step = 2),
                child: Text(l10n.backBtn),
              ),
              TextButton(
                onPressed: _saving
                    ? null
                    : () => _finishOnboarding(skipBackupPassword: true),
                child: Text(l10n.skipBtn),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LanguageOptionTile extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _LanguageOptionTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? SaakhColors.accentTeal
                : Colors.white.withValues(alpha: 0.2),
            width: selected ? 2 : 1,
          ),
          color: selected
              ? SaakhColors.accentTeal.withValues(alpha: 0.14)
              : Colors.transparent,
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? SaakhColors.accentTeal : null,
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
