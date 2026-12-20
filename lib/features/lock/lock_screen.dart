import 'package:flutter/foundation.dart' show ValueListenable;
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';

/// Maximum PIN length. The PIN auto-submits when this many digits are typed;
/// shorter PINs can be submitted with the Continue button.
const int _kPinLength = 6;
const double _kKeySize = 68;

class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  /// Duration to use for the AnimatedSwitcher that swaps LockScreen <-> app.
  static const Duration transitionDuration = Duration(milliseconds: 550);

  /// Premium unlock transition. Use it as `transitionBuilder` of an
  /// [AnimatedSwitcher] so the lock screen softly expands + dissolves while
  /// the app fades in underneath:
  ///
  /// ```dart
  /// AnimatedSwitcher(
  ///   duration: LockScreen.transitionDuration,
  ///   transitionBuilder: LockScreen.unlockTransition,
  ///   child: locked
  ///       ? const LockScreen(key: ValueKey('lock'))
  ///       : const HomeShell(key: ValueKey('home')),
  /// )
  /// ```
  static Widget unlockTransition(Widget child, Animation<double> animation) {
    final curved = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: curved.drive(Tween<double>(begin: 1.06, end: 1.0)),
        child: child,
      ),
    );
  }

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen>
    with TickerProviderStateMixin {
  // PIN lives in a ValueNotifier so only the dots / button rebuild per key press.
  final ValueNotifier<String> _pin = ValueNotifier<String>('');

  late final AnimationController _entrance;
  late final AnimationController _shake;

  Timer? _cooldownTimer;
  Timer? _autoSubmitTimer;

  bool _checking = false; // waiting for PIN verification result
  bool _resetting = false; // wrong-PIN shake in progress
  bool _unlocked = false; // success state
  bool _wrongPin = false; // show wrong-PIN message / red dots
  bool _biometricBusy = false;

  @override
  void initState() {
    super.initState();
    final low = ref.read(appPreferencesProvider).lowRamMode;
    _entrance = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: low ? 250 : 800),
    )..forward();
    _shake = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: low ? 300 : 450),
    );

    // If the app is opened while a lockout is still active, keep the
    // countdown alive (the old code only started it after a wrong attempt).
    if (ref.read(appGateProvider).isLockedOut) _ensureCooldownTicker();

    unawaited(_autoBiometric());
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _autoSubmitTimer?.cancel();
    _entrance.dispose();
    _shake.dispose();
    _pin.dispose();
    super.dispose();
  }

  // ───────────────────────── Biometrics ─────────────────────────

  Future<void> _autoBiometric() async {
    // Let the entrance animation breathe before the system sheet appears.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    if (!ref.read(appPreferencesProvider).biometricEnabled) return;
    if (ref.read(appGateProvider).isLockedOut) return;
    await _tryBiometric();
  }

  Future<void> _tryBiometric() async {
    if (_biometricBusy || !mounted) return;
    if (ref.read(appGateProvider).isLockedOut) return;
    _biometricBusy = true;
    try {
      final reason = AppLocalizations.of(context).unlockWithBiometric;
      await ref.read(appGateProvider.notifier).unlockWithBiometrics(reason);
    } catch (e, st) {
      // Sensor missing / cancelled / plugin error must never crash the screen.
      debugPrint('Biometric unlock failed: $e\n$st');
    } finally {
      _biometricBusy = false;
    }
  }

  // ───────────────────────── PIN input ─────────────────────────

  bool get _canInput =>
      !_checking &&
      !_resetting &&
      !_unlocked &&
      !ref.read(appGateProvider).isLockedOut;

  void _onDigit(String digit) {
    if (!_canInput) return;
    final current = _pin.value;
    if (current.length >= _kPinLength) return;
    if (_wrongPin) setState(() => _wrongPin = false);
    HapticFeedback.selectionClick();
    _pin.value = current + digit;
    if (_pin.value.length == _kPinLength) {
      // Tiny delay so the last dot visibly fills before verifying.
      _autoSubmitTimer?.cancel();
      _autoSubmitTimer = Timer(const Duration(milliseconds: 90), _submit);
    }
  }

  void _onBackspace() {
    if (!_canInput) return;
    final current = _pin.value;
    if (current.isEmpty) return;
    if (_wrongPin) setState(() => _wrongPin = false);
    HapticFeedback.selectionClick();
    _pin.value = current.substring(0, current.length - 1);
  }

  void _clearAll() {
    if (!_canInput) return;
    HapticFeedback.lightImpact();
    _pin.value = '';
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.backspace) {
      _onBackspace();
      return KeyEventResult.handled;
    }
    if (event is KeyRepeatEvent) return KeyEventResult.ignored;

    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      unawaited(_submit());
      return KeyEventResult.handled;
    }
    final ch = event.character;
    if (ch != null && ch.length == 1) {
      final code = ch.codeUnitAt(0);
      if (code >= 48 && code <= 57) {
        _onDigit(ch);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  // ───────────────────────── Verification ─────────────────────────

  Future<void> _submit() async {
    if (!mounted || !_canInput) return;
    final pin = _pin.value;
    if (pin.isEmpty) return;

    setState(() {
      _checking = true;
      _wrongPin = false;
    });

    var ok = false;
    try {
      ok = await ref.read(appGateProvider.notifier).unlockWithPin(pin);
    } catch (e, st) {
      debugPrint('PIN verification failed: $e\n$st');
    }
    if (!mounted) return;

    if (ok) {
      HapticFeedback.mediumImpact();
      setState(() {
        _checking = false;
        _unlocked = true;
      });
      return;
    }
    await _onWrongPin();
  }

  Future<void> _onWrongPin() async {
    HapticFeedback.heavyImpact();
    setState(() {
      _checking = false;
      _resetting = true;
      _wrongPin = true;
    });
    _shake.forward(from: 0);
    if (ref.read(appGateProvider).isLockedOut) _ensureCooldownTicker();

    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    _pin.value = '';
    setState(() => _resetting = false);
  }

  // ───────────────────────── Lockout countdown ─────────────────────────

  void _ensureCooldownTicker() {
    if (_cooldownTimer?.isActive ?? false) return;
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      final locked = ref.read(appGateProvider).isLockedOut;
      setState(() {
        if (!locked) _wrongPin = false;
      });
      if (!locked) t.cancel();
    });
  }

  // ───────────────────────── UI ─────────────────────────

  Widget _reveal(double begin, double end, Widget child) {
    final a = _entrance.drive(
      CurveTween(curve: Interval(begin, end, curve: Curves.easeOutCubic)),
    );
    return FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: a.drive(
          Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero),
        ),
        child: child,
      ),
    );
  }

  Widget _buildKeypad({
    required bool enabled,
    required bool showBiometric,
    required String biometricLabel,
    required String backspaceLabel,
  }) {
    Widget digit(String d) => _KeyButton(
          label: d,
          onTap: enabled ? () => _onDigit(d) : null,
        );

    Widget row(List<Widget> children) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: children,
          ),
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row([digit('1'), digit('2'), digit('3')]),
        row([digit('4'), digit('5'), digit('6')]),
        row([digit('7'), digit('8'), digit('9')]),
        row([
          showBiometric
              ? _KeyButton(
                  icon: Icons.fingerprint,
                  filled: false,
                  semanticLabel: biometricLabel,
                  onTap: enabled ? () => unawaited(_tryBiometric()) : null,
                )
              : const SizedBox.square(dimension: _kKeySize),
          digit('0'),
          _KeyButton(
            icon: Icons.backspace_outlined,
            filled: false,
            semanticLabel: backspaceLabel,
            onTap: enabled ? _onBackspace : null,
            onLongPress: enabled ? _clearAll : null,
          ),
        ]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final prefs = ref.watch(appPreferencesProvider);
    final gate = ref.watch(appGateProvider);

    ref.listen(appGateProvider, (_, next) {
      if (next.isLockedOut) _ensureCooldownTicker();
    });

    final locked = gate.isLockedOut;
    final canInput = !_checking && !_resetting && !_unlocked && !locked;

    final String? message = locked
        ? l10n.tooManyAttemptsError(gate.remainingLockoutSeconds)
        : (_wrongPin ? l10n.wrongPinError : null);

    final accent = SaakhColors.accentTeal;
    final danger = SaakhColors.dangerRed;

    return Scaffold(
      body: GradientScaffoldBackground(
        child: SafeArea(
          child: Focus(
            autofocus: true,
            onKeyEvent: _onKey,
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
                        _reveal(
                          0.0,
                          0.5,
                          Center(
                            child: _LockBadge(
                              unlocked: _unlocked,
                              glow: !prefs.lowRamMode,
                              color: accent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        _reveal(
                          0.1,
                          0.6,
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                l10n.lockScreenTitle,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l10n.lockScreenSubtitle,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: cs.onSurface.withAlpha(170),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 28),
                        _reveal(
                          0.2,
                          0.7,
                          Semantics(
                            label: l10n.enterPinLabel,
                            child: Center(
                              child: _PinDots(
                                pin: _pin,
                                length: _kPinLength,
                                shake: _shake,
                                fillColor: _wrongPin ? danger : accent,
                                idleColor: cs.onSurface.withAlpha(100),
                              ),
                            ),
                          ),
                        ),
                        // Fixed-height status area: layout never jumps.
                        SizedBox(
                          height: 44,
                          child: Center(
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 200),
                              child: message == null
                                  ? const SizedBox.shrink(
                                      key: ValueKey<String>('none'),
                                    )
                                  : Semantics(
                                      liveRegion: true,
                                      key: ValueKey<String>(
                                        locked ? 'locked' : 'wrong',
                                      ),
                                      child: Text(
                                        message,
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(color: danger),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                        _reveal(
                          0.3,
                          0.9,
                          _buildKeypad(
                            enabled: canInput,
                            showBiometric: prefs.biometricEnabled,
                            biometricLabel: l10n.unlockWithBiometric,
                            backspaceLabel: MaterialLocalizations.of(context)
                                .deleteButtonTooltip,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _reveal(
                          0.4,
                          1.0,
                          ValueListenableBuilder<String>(
                            valueListenable: _pin,
                            builder: (context, pin, child) {
                              return ElevatedButton(
                                onPressed: (canInput && pin.isNotEmpty)
                                    ? _submit
                                    : null,
                                child: _checking
                                    ? const SizedBox(
                                        height: 22,
                                        width: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                        ),
                                      )
                                    : Text(l10n.continueBtn),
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
      ),
    );
  }
}

// ───────────────────────── Components ─────────────────────────

/// Shield/lock badge that morphs to an open lock on success.
class _LockBadge extends StatelessWidget {
  const _LockBadge({
    required this.unlocked,
    required this.glow,
    required this.color,
  });

  final bool unlocked;
  final bool glow;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: AnimatedScale(
          scale: unlocked ? 1.12 : 1.0,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOut,
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withAlpha(unlocked ? 46 : 28),
              boxShadow: glow
                  ? [
                      BoxShadow(
                        color: color.withAlpha(unlocked ? 110 : 55),
                        blurRadius: unlocked ? 40 : 28,
                        spreadRadius: unlocked ? 4 : 1,
                      ),
                    ]
                  : null,
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              transitionBuilder: (child, anim) => ScaleTransition(
                scale: anim,
                child: FadeTransition(opacity: anim, child: child),
              ),
              child: Icon(
                unlocked
                    ? Icons.lock_open_rounded
                    : Icons.lock_outline_rounded,
                key: ValueKey<bool>(unlocked),
                size: 44,
                color: color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// PIN dots. Listens to the PIN notifier itself, so typing never rebuilds
/// the rest of the screen. Shakes horizontally on a wrong PIN.
class _PinDots extends StatelessWidget {
  const _PinDots({
    required this.pin,
    required this.length,
    required this.shake,
    required this.fillColor,
    required this.idleColor,
  });

  final ValueListenable<String> pin;
  final int length;
  final Animation<double> shake;
  final Color fillColor;
  final Color idleColor;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: shake,
        builder: (context, child) {
          final t = shake.value;
          final dx = math.sin(t * math.pi * 6) * 12 * (1 - t);
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
        child: ValueListenableBuilder<String>(
          valueListenable: pin,
          builder: (context, value, child) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: List<Widget>.generate(
                length,
                (i) => _Dot(
                  filled: i < value.length,
                  fillColor: fillColor,
                  idleColor: idleColor,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({
    required this.filled,
    required this.fillColor,
    required this.idleColor,
  });

  final bool filled;
  final Color fillColor;
  final Color idleColor;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: filled ? 1.0 : 0.85,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutBack,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        margin: const EdgeInsets.symmetric(horizontal: 7),
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: filled ? fillColor : Colors.transparent,
          border: Border.all(
            color: filled ? fillColor : idleColor,
            width: 1.6,
          ),
        ),
      ),
    );
  }
}

/// Round keypad button with ripple + disabled fade.
class _KeyButton extends StatelessWidget {
  const _KeyButton({
    this.label,
    this.icon,
    this.onTap,
    this.onLongPress,
    this.semanticLabel,
    this.filled = true,
  }) : assert(label != null || icon != null);

  final String? label;
  final IconData? icon;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? semanticLabel;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final accent = SaakhColors.accentTeal;

    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      onTap: onTap,
      child: AnimatedOpacity(
        opacity: onTap == null ? 0.4 : 1.0,
        duration: const Duration(milliseconds: 150),
        child: SizedBox.square(
          dimension: _kKeySize,
          child: Material(
            color: filled ? cs.onSurface.withAlpha(18) : Colors.transparent,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              splashColor: accent.withAlpha(50),
              highlightColor: accent.withAlpha(25),
              child: Center(
                child: icon != null
                    ? Icon(icon, size: 26, color: cs.onSurface.withAlpha(200))
                    : Text(
                        label!,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w500,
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
