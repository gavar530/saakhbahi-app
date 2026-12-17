import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import 'biometric_service.dart';
import 'crypto_service.dart';
import 'key_manager.dart';
import 'screen_security_service.dart';
import 'secure_kv_store.dart';

final secureKvStoreProvider = Provider<SecureKvStore>((ref) {
  return KeystoreSecureKvStore();
});

final cryptoServiceProvider = Provider<CryptoService>((ref) {
  return CryptoService();
});

final keyManagerProvider = Provider<KeyManager>((ref) {
  return KeyManager(
    store: ref.watch(secureKvStoreProvider),
    crypto: ref.watch(cryptoServiceProvider),
  );
});

final biometricServiceProvider = Provider<BiometricService>((ref) {
  return BiometricService();
});

final screenSecurityServiceProvider = Provider<ScreenSecurityService>((ref) {
  return ScreenSecurityService();
});

/// Opens the encrypted Drift database using the Android Keystore-managed 256-bit key.
final appDatabaseProvider = FutureProvider<AppDatabase>((ref) async {
  final keyManager = ref.watch(keyManagerProvider);
  final keyHex = await keyManager.getOrCreateDatabaseKeyHex();
  final db = await AppDatabase.openEncrypted(encryptionKeyHex: keyHex);
  ref.onDispose(() {
    db.close();
  });
  return db;
});

/// Global app preferences state (language, theme, low-RAM mode, screenshot guard).
class AppPreferencesState {
  final Locale locale;
  final ThemeMode themeMode;
  final bool lowRamMode;
  final bool screenshotBlocked;
  final int autoLockSeconds;
  final bool biometricEnabled;

  const AppPreferencesState({
    this.locale = const Locale('hi'),
    this.themeMode = ThemeMode.dark,
    this.lowRamMode = false,
    this.screenshotBlocked = true,
    this.autoLockSeconds = 60,
    this.biometricEnabled = false,
  });

  AppPreferencesState copyWith({
    Locale? locale,
    ThemeMode? themeMode,
    bool? lowRamMode,
    bool? screenshotBlocked,
    int? autoLockSeconds,
    bool? biometricEnabled,
  }) {
    return AppPreferencesState(
      locale: locale ?? this.locale,
      themeMode: themeMode ?? this.themeMode,
      lowRamMode: lowRamMode ?? this.lowRamMode,
      screenshotBlocked: screenshotBlocked ?? this.screenshotBlocked,
      autoLockSeconds: autoLockSeconds ?? this.autoLockSeconds,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
    );
  }
}

class AppPreferencesNotifier extends Notifier<AppPreferencesState> {
  @override
  AppPreferencesState build() {
    _hydrateFromKeystore();
    return const AppPreferencesState();
  }

  Future<void> _hydrateFromKeystore() async {
    final km = ref.read(keyManagerProvider);
    final screenSec = ref.read(screenSecurityServiceProvider);
    final blocked = await km.isScreenshotBlocked();
    final autoLock = await km.getAutoLockSeconds();
    final bio = await km.isBiometricEnabled();
    await screenSec.setScreenshotBlocked(blocked);

    state = state.copyWith(
      screenshotBlocked: blocked,
      autoLockSeconds: autoLock,
      biometricEnabled: bio,
    );
  }

  void setLocale(Locale locale) {
    state = state.copyWith(locale: locale);
  }

  void setThemeMode(ThemeMode mode) {
    state = state.copyWith(themeMode: mode);
  }

  void setLowRamMode(bool enabled) {
    state = state.copyWith(lowRamMode: enabled);
  }

  Future<void> setScreenshotBlocked(bool blocked) async {
    await ref.read(keyManagerProvider).setScreenshotBlocked(blocked);
    await ref.read(screenSecurityServiceProvider).setScreenshotBlocked(blocked);
    state = state.copyWith(screenshotBlocked: blocked);
  }

  Future<void> setAutoLockSeconds(int seconds) async {
    await ref.read(keyManagerProvider).setAutoLockSeconds(seconds);
    state = state.copyWith(autoLockSeconds: seconds);
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    await ref.read(keyManagerProvider).setBiometricEnabled(enabled);
    state = state.copyWith(biometricEnabled: enabled);
  }
}

final appPreferencesProvider =
    NotifierProvider<AppPreferencesNotifier, AppPreferencesState>(
  AppPreferencesNotifier.new,
);

/// Lock & Onboarding gate state.
enum AppGateStatus { loading, onboarding, locked, unlocked }

class AppGateState {
  final AppGateStatus status;
  final int failedAttempts;
  final DateTime? lockoutUntil;
  final DateTime? backgroundedAt;

  const AppGateState({
    required this.status,
    this.failedAttempts = 0,
    this.lockoutUntil,
    this.backgroundedAt,
  });

  bool get isLockedOut =>
      lockoutUntil != null && DateTime.now().isBefore(lockoutUntil!);

  int get remainingLockoutSeconds {
    if (lockoutUntil == null) return 0;
    final diff = lockoutUntil!.difference(DateTime.now()).inSeconds;
    return diff > 0 ? diff : 0;
  }

  AppGateState copyWith({
    AppGateStatus? status,
    int? failedAttempts,
    DateTime? lockoutUntil,
    bool clearLockout = false,
    DateTime? backgroundedAt,
    bool clearBackgrounded = false,
  }) {
    return AppGateState(
      status: status ?? this.status,
      failedAttempts: failedAttempts ?? this.failedAttempts,
      lockoutUntil: clearLockout ? null : (lockoutUntil ?? this.lockoutUntil),
      backgroundedAt:
          clearBackgrounded ? null : (backgroundedAt ?? this.backgroundedAt),
    );
  }
}

class AppGateNotifier extends Notifier<AppGateState> {
  @override
  AppGateState build() {
    _initialize();
    return const AppGateState(status: AppGateStatus.loading);
  }

  Future<void> _initialize() async {
    final km = ref.read(keyManagerProvider);
    final onboarded = await km.isOnboardingCompleted();
    if (!onboarded) {
      state = const AppGateState(status: AppGateStatus.onboarding);
      return;
    }
    final hasPin = await km.hasPin();
    state = AppGateState(
      status: hasPin ? AppGateStatus.locked : AppGateStatus.unlocked,
    );
  }

  Future<void> completeOnboarding() async {
    await ref.read(keyManagerProvider).setOnboardingCompleted(true);
    state = const AppGateState(status: AppGateStatus.unlocked);
  }

  void lockNow() {
    if (state.status == AppGateStatus.unlocked) {
      state = state.copyWith(status: AppGateStatus.locked);
    }
  }

  void onAppBackgrounded() {
    if (state.status == AppGateStatus.unlocked) {
      state = state.copyWith(backgroundedAt: DateTime.now());
    }
  }

  void onAppResumed() {
    if (state.status != AppGateStatus.unlocked || state.backgroundedAt == null) {
      return;
    }
    final timeoutSeconds = ref.read(appPreferencesProvider).autoLockSeconds;
    final elapsed = DateTime.now().difference(state.backgroundedAt!).inSeconds;
    if (elapsed >= timeoutSeconds) {
      state = state.copyWith(
        status: AppGateStatus.locked,
        clearBackgrounded: true,
      );
    } else {
      state = state.copyWith(clearBackgrounded: true);
    }
  }

  Future<bool> unlockWithPin(String pin) async {
    if (state.isLockedOut) return false;
    final ok = await ref.read(keyManagerProvider).verifyPin(pin);
    if (ok) {
      state = const AppGateState(
        status: AppGateStatus.unlocked,
        failedAttempts: 0,
      );
      return true;
    }

    final attempts = state.failedAttempts + 1;
    DateTime? lockout;
    if (attempts >= 5) {
      // Exponential backoff: 30s, 60s, 120s...
      final backoffSeconds = 30 * (1 << (attempts - 5).clamp(0, 4));
      lockout = DateTime.now().add(Duration(seconds: backoffSeconds));
    }
    state = state.copyWith(
      failedAttempts: attempts,
      lockoutUntil: lockout,
    );
    return false;
  }

  Future<bool> unlockWithBiometrics(String reason) async {
    if (state.isLockedOut) return false;
    final bioEnabled = ref.read(appPreferencesProvider).biometricEnabled;
    if (!bioEnabled) return false;
    final ok = await ref.read(biometricServiceProvider).authenticate(reason: reason);
    if (ok) {
      state = const AppGateState(
        status: AppGateStatus.unlocked,
        failedAttempts: 0,
      );
    }
    return ok;
  }
}

final appGateProvider = NotifierProvider<AppGateNotifier, AppGateState>(
  AppGateNotifier.new,
);
