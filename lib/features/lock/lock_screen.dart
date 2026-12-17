import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';

class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  final _pinCtrl = TextEditingController();
  bool _verifying = false;
  String? _errorText;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _tryBiometricOnLaunch();
    });
  }

  Future<void> _tryBiometricOnLaunch() async {
    final prefs = ref.read(appPreferencesProvider);
    if (!prefs.biometricEnabled || !mounted) return;
    final reason = AppLocalizations.of(context).unlockWithBiometric;
    await ref.read(appGateProvider.notifier).unlockWithBiometrics(reason);
  }

  Future<void> _submitPin() async {
    final l10n = AppLocalizations.of(context);
    final gate = ref.read(appGateProvider);
    if (gate.isLockedOut) {
      setState(() {
        _errorText = l10n.tooManyAttemptsError(gate.remainingLockoutSeconds);
      });
      return;
    }

    setState(() {
      _verifying = true;
      _errorText = null;
    });

    final ok = await ref
        .read(appGateProvider.notifier)
        .unlockWithPin(_pinCtrl.text.trim());

    if (!mounted) return;
    setState(() => _verifying = false);

    if (!ok) {
      _pinCtrl.clear();
      final updatedGate = ref.read(appGateProvider);
      if (updatedGate.isLockedOut) {
        _startCooldownTicker();
        setState(() {
          _errorText =
              l10n.tooManyAttemptsError(updatedGate.remainingLockoutSeconds);
        });
      } else {
        setState(() => _errorText = l10n.wrongPinError);
      }
    }
  }

  void _startCooldownTicker() {
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      final gate = ref.read(appGateProvider);
      if (!gate.isLockedOut) {
        t.cancel();
        setState(() => _errorText = null);
      } else {
        setState(() {
          _errorText = AppLocalizations.of(context)
              .tooManyAttemptsError(gate.remainingLockoutSeconds);
        });
      }
    });
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _pinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final gate = ref.watch(appGateProvider);

    return Scaffold(
      body: GradientScaffoldBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: GlassCard(
                  lowRamMode: prefs.lowRamMode,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.shield_outlined,
                          size: 56, color: SaakhColors.accentTeal),
                      const SizedBox(height: 16),
                      Text(
                        l10n.lockScreenTitle,
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.lockScreenSubtitle,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _pinCtrl,
                        keyboardType: TextInputType.number,
                        obscureText: true,
                        maxLength: 6,
                        enabled: !_verifying && !gate.isLockedOut,
                        onSubmitted: (_) => _submitPin(),
                        decoration: InputDecoration(
                          labelText: l10n.enterPinLabel,
                          prefixIcon: const Icon(Icons.pin_outlined),
                        ),
                      ),
                      if (_errorText != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _errorText!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: SaakhColors.dangerRed),
                        ),
                      ],
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed:
                            (_verifying || gate.isLockedOut) ? null : _submitPin,
                        child: _verifying
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5),
                              )
                            : Text(l10n.continueBtn),
                      ),
                      if (prefs.biometricEnabled) ...[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: gate.isLockedOut
                              ? null
                              : () => ref
                                  .read(appGateProvider.notifier)
                                  .unlockWithBiometrics(
                                    l10n.unlockWithBiometric,
                                  ),
                          icon: const Icon(Icons.fingerprint),
                          label: Text(l10n.unlockWithBiometric),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
