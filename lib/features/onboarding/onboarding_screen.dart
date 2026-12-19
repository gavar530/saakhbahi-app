import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';

/// Tiny helper for the few strings that have no ARB key yet
/// (error snackbar, show/hide password). Move them to the ARB files if you like.
String _tr(BuildContext context, String hi, String en) {
  return Localizations.localeOf(context).languageCode == 'hi' ? hi : en;
}

/// Brand colors for the current brightness (gradient buttons, logo, progress).
class _Brand {
  const _Brand({
    required this.a,
    required this.b,
    required this.onGradient,
    required this.isDark,
  });

  final Color a;
  final Color b;
  final Color onGradient;
  final bool isDark;

  factory _Brand.of(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark
        ? const _Brand(
            a: SaakhColors.accentTeal,
            b: SaakhColors.accentSky,
            onGradient: Color(0xFF032B29),
            isDark: true,
          )
        : const _Brand(
            a: SaakhColors.accentTealDark,
            b: SaakhColors.accentSkyDark,
            onGradient: Colors.white,
            isDark: false,
          );
  }

  LinearGradient get gradient => LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [a, b],
      );
}

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const int _totalSteps = 4;

  int _step = 0;
  bool _saving = false;
  final ScrollController _scrollCtrl = ScrollController();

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
  bool _ackError = false;
  String? _backupError;

  @override
  void initState() {
    super.initState();
    _checkBiometrics();
  }

  Future<void> _checkBiometrics() async {
    bool available = false;
    try {
      available = await ref.read(biometricServiceProvider).isAvailable();
    } catch (_) {
      available = false;
    }
    if (mounted) {
      setState(() => _biometricAvailable = available);
    }
  }

  @override
  void dispose() {
    // Drop secrets from the text controllers before disposing them.
    _pinCtrl.clear();
    _confirmPinCtrl.clear();
    _backupPassCtrl.clear();
    _confirmBackupPassCtrl.clear();

    _scrollCtrl.dispose();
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

  // ---------------------------------------------------------------------------
  // Logic
  // ---------------------------------------------------------------------------

  void _goTo(int step) {
    if (_saving || step == _step) return;
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    setState(() => _step = step);
    if (_scrollCtrl.hasClients) _scrollCtrl.jumpTo(0);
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
      HapticFeedback.mediumImpact();
      setState(() => _pinError = l10n.pinTooShortError);
      return;
    }
    if (pin != confirm) {
      HapticFeedback.mediumImpact();
      setState(() => _pinError = l10n.pinMismatchError);
      return;
    }
    setState(() => _pinError = null);
    _goTo(3);
  }

  int _passwordScore(String p) {
    if (p.isEmpty) return 0;
    final bool hasLower = RegExp(r'[a-z]').hasMatch(p);
    final bool hasUpper = RegExp(r'[A-Z]').hasMatch(p);
    final bool hasDigit = RegExp(r'\d').hasMatch(p);
    final bool hasSymbol = RegExp(r'[^A-Za-z0-9]').hasMatch(p);
    final int variety = [hasLower, hasUpper, hasDigit, hasSymbol]
        .where((flag) => flag)
        .length;

    int score = 0;
    if (p.length >= 8) score++;
    if (p.length >= 12) score++;
    if (variety >= 3) score++;
    if (variety == 4 || p.length >= 16) score++;
    if (p.length < 8) score = math.min(score, 1);
    return math.max(1, score);
  }

  Future<void> _finishOnboarding({required bool skipBackupPassword}) async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context);

    if (!skipBackupPassword) {
      final pass = _backupPassCtrl.text;
      final confirm = _confirmBackupPassCtrl.text;
      if (pass.length < 8) {
        HapticFeedback.mediumImpact();
        setState(() => _backupError = l10n.backupPasswordTooShort);
        return;
      }
      if (pass != confirm) {
        HapticFeedback.mediumImpact();
        setState(() => _backupError = l10n.backupPasswordMismatch);
        return;
      }
      if (!_backupWarningAck) {
        HapticFeedback.mediumImpact();
        setState(() {
          _backupError = null;
          _ackError = true;
        });
        return;
      }
    }

    setState(() {
      _saving = true;
      _backupError = null;
      _ackError = false;
    });

    try {
      final km = ref.read(keyManagerProvider);
      final prefsNotifier = ref.read(appPreferencesProvider.notifier);

      // 1. Persist PIN & security settings in Android Keystore
      await km.setPin(_pinCtrl.text.trim());
      await prefsNotifier
          .setBiometricEnabled(_enableBiometric && _biometricAvailable);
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
    } catch (_) {
      // The old code had no catch: any failure was an unhandled exception and
      // the user saw nothing.
      if (mounted) {
        HapticFeedback.heavyImpact();
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                _tr(
                  context,
                  'कुछ गड़बड़ हो गई। कृपया दोबारा कोशिश करें।',
                  'Something went wrong. Please try again.',
                ),
              ),
            ),
          );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final bool lowRam = prefs.lowRamMode;
    final bool isHindi = prefs.locale.languageCode == 'hi';

    final Widget content = switch (_step) {
      0 => _buildLanguageStep(l10n, isHindi),
      1 => _buildProfileStep(l10n),
      2 => _buildSecurityStep(l10n),
      _ => _buildBackupPasswordStep(l10n),
    };

    return PopScope(
      // Android back button goes to the previous step instead of closing the app.
      canPop: _step == 0 && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (!_saving && _step > 0) _goTo(_step - 1);
      },
      child: Scaffold(
        body: GradientScaffoldBackground(
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TopBar(
                        step: _step,
                        total: _totalSteps,
                        backTooltip: l10n.backBtn,
                        onBack: _saving ? null : () => _goTo(_step - 1),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            return SingleChildScrollView(
                              controller: _scrollCtrl,
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              padding: const EdgeInsets.only(bottom: 12),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight:
                                      math.max(0.0, constraints.maxHeight - 12),
                                ),
                                // Short steps sit in the middle of the screen.
                                child: Align(
                                  alignment: Alignment.center,
                                  // The glass card stays; only its CONTENT fades,
                                  // because fading a BackdropFilter looks glitchy.
                                  child: GlassCard(
                                    lowRamMode: lowRam,
                                    strong: true,
                                    padding: const EdgeInsets.all(22),
                                    child: AnimatedSize(
                                      duration:
                                          const Duration(milliseconds: 260),
                                      curve: Curves.easeOutCubic,
                                      alignment: Alignment.topCenter,
                                      child: AnimatedSwitcher(
                                        duration:
                                            const Duration(milliseconds: 260),
                                        switchInCurve: Curves.easeOut,
                                        switchOutCurve: Curves.easeIn,
                                        layoutBuilder:
                                            (current, previous) => Stack(
                                          fit: StackFit.passthrough,
                                          alignment: Alignment.topCenter,
                                          children: [
                                            ...previous,
                                            if (current != null) current,
                                          ],
                                        ),
                                        child: KeyedSubtree(
                                          key: ValueKey<int>(_step),
                                          child: content,
                                        ),
                                      ),
                                    ),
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
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Step 0 - Welcome & language
  // ---------------------------------------------------------------------------

  Widget _buildLanguageStep(AppLocalizations l10n, bool isHindi) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return _Stagger(
      children: [
        const Center(child: _LogoMark()),
        const SizedBox(height: 20),
        _GradientTitle(l10n.onboardingWelcomeTitle),
        const SizedBox(height: 8),
        Text(
          l10n.appTagline,
          textAlign: TextAlign.center,
          style: textTheme.titleSmall?.copyWith(color: scheme.primary),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.onboardingWelcomeSubtitle,
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        _SectionLabel(icon: Icons.translate_rounded, text: l10n.chooseLanguage),
        const SizedBox(height: 10),
        _LanguageOptionTile(
          glyph: 'अ',
          label: l10n.hindiLabel,
          selected: isHindi,
          onTap: () {
            HapticFeedback.selectionClick();
            ref
                .read(appPreferencesProvider.notifier)
                .setLocale(const Locale('hi'));
          },
        ),
        const SizedBox(height: 10),
        _LanguageOptionTile(
          glyph: 'A',
          label: l10n.englishLabel,
          selected: !isHindi,
          onTap: () {
            HapticFeedback.selectionClick();
            ref
                .read(appPreferencesProvider.notifier)
                .setLocale(const Locale('en'));
          },
        ),
        const SizedBox(height: 18),
        _TrustBadge(text: l10n.encryptedOfflineBadge),
        const SizedBox(height: 22),
        _GradientButton(
          label: l10n.continueBtn,
          icon: Icons.arrow_forward_rounded,
          onPressed: () => _goTo(1),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Step 1 - Profile (optional)
  // ---------------------------------------------------------------------------

  Widget _buildProfileStep(AppLocalizations l10n) {
    return _Stagger(
      children: [
        _StepHeader(
          icon: Icons.person_rounded,
          title: l10n.profileStepTitle,
          subtitle: l10n.profileStepSubtitle,
        ),
        const SizedBox(height: 22),
        TextField(
          controller: _nameCtrl,
          textInputAction: TextInputAction.next,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: l10n.fullNameLabel,
            prefixIcon: const Icon(Icons.person_outline_rounded),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _phoneCtrl,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9+\-\s()]')),
            LengthLimitingTextInputFormatter(20),
          ],
          decoration: InputDecoration(
            labelText: l10n.phoneLabel,
            prefixIcon: const Icon(Icons.phone_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: l10n.emailLabel,
            prefixIcon: const Icon(Icons.alternate_email_rounded),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _addressCtrl,
          maxLines: 2,
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: l10n.addressLabel,
            prefixIcon: const Icon(Icons.location_on_outlined),
          ),
        ),
        const SizedBox(height: 24),
        _GradientButton(
          label: l10n.continueBtn,
          icon: Icons.arrow_forward_rounded,
          onPressed: () => _goTo(2),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: () => _goTo(0),
              child: Text(l10n.backBtn),
            ),
            TextButton(
              onPressed: () {
                _nameCtrl.clear();
                _phoneCtrl.clear();
                _emailCtrl.clear();
                _addressCtrl.clear();
                _goTo(2);
              },
              child: Text(l10n.skipBtn),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Step 2 - PIN & security
  // ---------------------------------------------------------------------------

  Widget _buildSecurityStep(AppLocalizations l10n) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    final options = <(int, String)>[
      (0, l10n.autoLockImmediate),
      (30, l10n.autoLock30s),
      (60, l10n.autoLock1m),
      (300, l10n.autoLock5m),
    ];

    return _Stagger(
      children: [
        _StepHeader(
          icon: Icons.lock_rounded,
          title: l10n.securityStepTitle,
          subtitle: l10n.securityStepSubtitle,
        ),
        const SizedBox(height: 22),
        _SecretField(
          controller: _pinCtrl,
          label: l10n.enterPinLabel,
          icon: Icons.lock_outline_rounded,
          isPin: true,
          textInputAction: TextInputAction.next,
          onChanged: (_) {
            if (_pinError != null) setState(() => _pinError = null);
          },
        ),
        const SizedBox(height: 12),
        _SecretField(
          controller: _confirmPinCtrl,
          label: l10n.confirmPinLabel,
          icon: Icons.lock_reset_rounded,
          isPin: true,
          textInputAction: TextInputAction.done,
          onChanged: (_) {
            if (_pinError != null) setState(() => _pinError = null);
          },
          onSubmitted: (_) => _validatePinAndNext(),
        ),
        _ErrorBanner(_pinError),
        const SizedBox(height: 16),
        _Panel(
          child: SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            secondary: Icon(Icons.fingerprint_rounded, color: scheme.primary),
            title: Text(
              l10n.enableBiometricLabel,
              style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            subtitle: _biometricAvailable
                ? null
                : Text(
                    l10n.biometricUnavailable,
                    style: textTheme.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
            value: _enableBiometric && _biometricAvailable,
            onChanged: _biometricAvailable
                ? (v) {
                    HapticFeedback.selectionClick();
                    setState(() => _enableBiometric = v);
                  }
                : null,
          ),
        ),
        const SizedBox(height: 10),
        _Panel(
          child: SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            secondary:
                Icon(Icons.screenshot_monitor_rounded, color: scheme.primary),
            title: Text(
              l10n.blockScreenshotsLabel,
              style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            value: _blockScreenshots,
            onChanged: (v) {
              HapticFeedback.selectionClick();
              setState(() => _blockScreenshots = v);
            },
          ),
        ),
        const SizedBox(height: 18),
        _SectionLabel(icon: Icons.timer_outlined, text: l10n.autoLockLabel),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in options)
              ChoiceChip(
                label: Text(option.$2),
                selected: _autoLockSeconds == option.$1,
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  setState(() => _autoLockSeconds = option.$1);
                },
              ),
          ],
        ),
        const SizedBox(height: 24),
        _GradientButton(
          label: l10n.continueBtn,
          icon: Icons.arrow_forward_rounded,
          onPressed: _validatePinAndNext,
        ),
        const SizedBox(height: 6),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: () => _goTo(1),
            child: Text(l10n.backBtn),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Step 3 - Backup password
  // ---------------------------------------------------------------------------

  Widget _buildBackupPasswordStep(AppLocalizations l10n) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final tokens = context.saakh;

    return _Stagger(
      children: [
        _StepHeader(
          icon: Icons.key_rounded,
          title: l10n.backupPasswordStepTitle,
          subtitle: l10n.backupPasswordStepSubtitle,
        ),
        const SizedBox(height: 18),
        DecoratedBox(
          decoration: BoxDecoration(
            color: tokens.giveSoft,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: tokens.give.withValues(alpha: 0.55)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, color: tokens.give),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.backupPasswordWarning,
                    style: textTheme.bodySmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        _SecretField(
          controller: _backupPassCtrl,
          label: l10n.backupPasswordLabel,
          icon: Icons.key_outlined,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() => _backupError = null),
        ),
        const SizedBox(height: 10),
        _StrengthMeter(score: _passwordScore(_backupPassCtrl.text)),
        const SizedBox(height: 12),
        _SecretField(
          controller: _confirmBackupPassCtrl,
          label: l10n.confirmBackupPasswordLabel,
          icon: Icons.key_rounded,
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() => _backupError = null),
        ),
        _ErrorBanner(_backupError),
        const SizedBox(height: 14),
        _Panel(
          error: _ackError,
          child: CheckboxListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 10),
            value: _backupWarningAck,
            onChanged: (v) => setState(() {
              _backupWarningAck = v ?? false;
              _ackError = false;
            }),
            title: Text(
              l10n.backupPasswordAck,
              style: textTheme.bodySmall?.copyWith(
                color: _ackError ? scheme.error : null,
                fontWeight: FontWeight.w600,
              ),
            ),
            controlAffinity: ListTileControlAffinity.leading,
          ),
        ),
        const SizedBox(height: 22),
        _GradientButton(
          label: l10n.finishBtn,
          icon: Icons.check_rounded,
          loading: _saving,
          onPressed: _saving
              ? null
              : () => _finishOnboarding(skipBackupPassword: false),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: _saving ? null : () => _goTo(2),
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
    );
  }
}

// =============================================================================
// Reusable pieces
// =============================================================================

/// Fades + slides its children in one after another (respects "reduce motion").
class _Stagger extends StatefulWidget {
  const _Stagger({required this.children});

  final List<Widget> children;

  @override
  State<_Stagger> createState() => _StaggerState();
}

class _StaggerState extends State<_Stagger>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final int animatedCount =
        widget.children.where((c) => c is! SizedBox).length;
    int index = 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final Widget child in widget.children)
          if (child is SizedBox)
            child // spacing
          else
            _reveal(index++, animatedCount, child),
      ],
    );
  }

  Widget _reveal(int i, int n, Widget child) {
    final double start = (i / n) * 0.5;
    final Animation<double> fade = _controller.drive(
      CurveTween(
        curve: Interval(start, start + 0.5, curve: Curves.easeOutCubic),
      ),
    );
    return FadeTransition(
      opacity: fade,
      child: SlideTransition(
        position: fade.drive(
          Tween<Offset>(begin: const Offset(0, 0.05), end: Offset.zero),
        ),
        child: child,
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.step,
    required this.total,
    required this.onBack,
    required this.backTooltip,
  });

  final int step;
  final int total;
  final VoidCallback? onBack;
  final String backTooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: 48,
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: step > 0
                ? IconButton(
                    onPressed: onBack,
                    tooltip: backTooltip,
                    icon: const Icon(Icons.arrow_back_rounded),
                  )
                : null,
          ),
          Expanded(
            child: Semantics(
              value: '${step + 1} / $total',
              child: _SegmentProgress(step: step, total: total),
            ),
          ),
          SizedBox(
            width: 48,
            child: Center(
              child: Text(
                '${step + 1}/$total',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentProgress extends StatelessWidget {
  const _SegmentProgress({required this.step, required this.total});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    final brand = _Brand.of(context);
    final scheme = Theme.of(context).colorScheme;

    return Row(
      children: List.generate(total, (i) {
        final bool active = i <= step;
        return Expanded(
          flex: i == step ? 2 : 1,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            height: 6,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              gradient: active ? brand.gradient : null,
              color: active ? null : scheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
        );
      }),
    );
  }
}

class _LogoMark extends StatelessWidget {
  const _LogoMark();

  @override
  Widget build(BuildContext context) {
    final brand = _Brand.of(context);

    return ExcludeSemantics(
      child: SizedBox(
        width: 104,
        height: 104,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: SweepGradient(
              colors: [brand.a, brand.b, SaakhColors.accentGold, brand.a],
            ),
            boxShadow: [
              BoxShadow(
                color: brand.a.withValues(alpha: 0.35),
                blurRadius: 36,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: brand.isDark ? const Color(0xFF0B2230) : Colors.white,
              ),
              child: Center(
                child: ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (bounds) =>
                      brand.gradient.createShader(bounds),
                  child: const Icon(
                    Icons.menu_book_rounded,
                    size: 46,
                    color: Colors.white,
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

class _GradientTitle extends StatelessWidget {
  const _GradientTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final brand = _Brand.of(context);
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => brand.gradient.createShader(bounds),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
      ),
    );
  }
}

class _StepHeader extends StatelessWidget {
  const _StepHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final brand = _Brand.of(context);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: brand.gradient,
              boxShadow: [
                BoxShadow(
                  color: brand.a.withValues(alpha: 0.30),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: SizedBox(
              width: 56,
              height: 56,
              child: Icon(icon, color: brand.onGradient, size: 28),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 20, color: scheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
      ],
    );
  }
}

class _TrustBadge extends StatelessWidget {
  const _TrustBadge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: scheme.primary.withValues(alpha: 0.10),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.30)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(Icons.verified_user_rounded, size: 22, color: scheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Soft rounded container used for switches and the checkbox.
class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.error = false});

  final Widget child;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: error ? scheme.error : scheme.outlineVariant,
          width: error ? 1.8 : 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner(this.message);

  final String? message;

  @override
  Widget build(BuildContext context) {
    final tokens = context.saakh;
    final scheme = Theme.of(context).colorScheme;

    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: message == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(
                liveRegion: true,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.error.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: scheme.error.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.error_outline_rounded,
                            size: 20, color: tokens.danger),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            message!,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: tokens.danger,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

/// PIN / password field with a show-hide eye, no keyboard learning and no
/// suggestions (so a PIN never ends up in the keyboard's dictionary).
class _SecretField extends StatefulWidget {
  const _SecretField({
    required this.controller,
    required this.label,
    required this.icon,
    this.isPin = false,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool isPin;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<_SecretField> createState() => _SecretFieldState();
}

class _SecretFieldState extends State<_SecretField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      obscureText: _obscure,
      obscuringCharacter: '●',
      keyboardType: widget.isPin ? TextInputType.number : TextInputType.text,
      inputFormatters: widget.isPin
          ? [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ]
          : null,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      textInputAction: widget.textInputAction,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      textAlign: widget.isPin ? TextAlign.center : TextAlign.start,
      style: widget.isPin
          ? const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: 6,
            )
          : null,
      decoration: InputDecoration(
        labelText: widget.label,
        prefixIcon: Icon(widget.icon),
        suffixIcon: IconButton(
          tooltip: _obscure
              ? _tr(context, 'दिखाएँ', 'Show')
              : _tr(context, 'छिपाएँ', 'Hide'),
          icon: Icon(
            _obscure
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
      ),
    );
  }
}

/// 4-bar password strength meter. The NUMBER of filled bars carries the
/// meaning too, so it works for color-blind users.
class _StrengthMeter extends StatelessWidget {
  const _StrengthMeter({required this.score});

  final int score; // 0..4

  @override
  Widget build(BuildContext context) {
    final tokens = context.saakh;
    final scheme = Theme.of(context).colorScheme;

    final Color color = switch (score) {
      <= 1 => tokens.danger,
      2 => tokens.give,
      3 => scheme.primary,
      _ => tokens.receive,
    };

    return Row(
      children: List.generate(4, (i) {
        final bool filled = i < score;
        return Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            height: 5,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              color: filled
                  ? color
                  : scheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
        );
      }),
    );
  }
}

/// Premium gradient call-to-action button with glow and press animation.
class _GradientButton extends StatefulWidget {
  const _GradientButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;

  @override
  State<_GradientButton> createState() => _GradientButtonState();
}

class _GradientButtonState extends State<_GradientButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final brand = _Brand.of(context);
    final bool enabled = widget.onPressed != null && !widget.loading;
    final bool dimmed = widget.onPressed == null && !widget.loading;

    return AnimatedScale(
      scale: _pressed ? 0.98 : 1,
      duration: const Duration(milliseconds: 90),
      child: AnimatedOpacity(
        opacity: dimmed ? 0.5 : 1,
        duration: const Duration(milliseconds: 150),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: brand.gradient,
            boxShadow: [
              BoxShadow(
                color: brand.a.withValues(alpha: 0.35),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: enabled ? widget.onPressed : null,
              onHighlightChanged: (value) => setState(() => _pressed = value),
              child: SizedBox(
                height: 56,
                child: Center(
                  child: widget.loading
                      ? SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.6,
                            color: brand.onGradient,
                          ),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                widget.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  height: 1.3,
                                  color: brand.onGradient,
                                ),
                              ),
                            ),
                            if (widget.icon != null) ...[
                              const SizedBox(width: 8),
                              Icon(widget.icon, size: 20, color: brand.onGradient),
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

class _LanguageOptionTile extends StatelessWidget {
  const _LanguageOptionTile({
    required this.glyph,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String glyph;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final brand = _Brand.of(context);

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: selected
              ? scheme.primary.withValues(alpha: 0.12)
              : scheme.onSurface.withValues(alpha: 0.03),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.18),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: selected ? brand.gradient : null,
                      color: selected
                          ? null
                          : scheme.onSurface.withValues(alpha: 0.08),
                    ),
                    child: Text(
                      glyph,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: selected ? brand.onGradient : scheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  ),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    color: selected ? scheme.primary : scheme.outline,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
