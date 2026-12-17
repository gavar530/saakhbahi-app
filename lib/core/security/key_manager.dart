import 'dart:convert';
import 'dart:typed_data';

import 'crypto_service.dart';
import 'secure_kv_store.dart';

/// Manages all cryptographic keys and lock credentials inside Android Keystore.
/// Zero sensitive values are ever logged or written to plain SharedPreferences.
class KeyManager {
  static const String _dbKeySlot = 'saakhbahi.db.encryption_key_v1';
  static const String _attachmentKeySlot = 'saakhbahi.attachments.master_key_v1';
  static const String _pinHashSlot = 'saakhbahi.lock.pin_argon2_v1';
  static const String _backupVerifierSlot = 'saakhbahi.backup.password_verifier_v1';
  static const String _biometricEnabledSlot = 'saakhbahi.lock.biometric_enabled';
  static const String _autoLockSecondsSlot = 'saakhbahi.lock.auto_lock_seconds';
  static const String _screenshotBlockedSlot = 'saakhbahi.security.screenshot_blocked';
  static const String _onboardingDoneSlot = 'saakhbahi.app.onboarding_completed';

  final SecureKvStore _store;
  final CryptoService _crypto;
  final Argon2Params _pinParams;
  final Argon2Params _backupParams;

  KeyManager({
    required SecureKvStore store,
    CryptoService? crypto,
    Argon2Params pinParams = Argon2Params.productionPin,
    Argon2Params backupParams = Argon2Params.productionBackup,
  })  : _store = store,
        _crypto = crypto ?? CryptoService(),
        _pinParams = pinParams,
        _backupParams = backupParams;

  /// Returns the 32-byte (256-bit) Database Encryption Key as 64-char hex.
  /// Generates and stores a new cryptographically random key on first launch.
  Future<String> getOrCreateDatabaseKeyHex() async {
    final existing = await _store.read(_dbKeySlot);
    if (existing != null && existing.length == 64) {
      return existing;
    }
    final keyBytes = _crypto.randomBytes(32);
    final hex = CryptoService.bytesToHex(keyBytes);
    await _store.write(_dbKeySlot, hex);
    return hex;
  }

  /// Returns the 32-byte (256-bit) master key for AES-256-GCM attachment encryption.
  Future<Uint8List> getOrCreateAttachmentKey() async {
    final existing = await _store.read(_attachmentKeySlot);
    if (existing != null && existing.length == 64) {
      return CryptoService.hexToBytes(existing);
    }
    final keyBytes = _crypto.randomBytes(32);
    await _store.write(_attachmentKeySlot, CryptoService.bytesToHex(keyBytes));
    return keyBytes;
  }

  /// Hashes and stores a 4-to-6 digit PIN using Argon2id with a random 16-byte salt.
  Future<void> setPin(String pin) async {
    if (!RegExp(r'^\d{4,6}$').hasMatch(pin)) {
      throw ArgumentError('PIN must be 4 to 6 numeric digits.');
    }
    final salt = _crypto.randomBytes(16);
    final hash = await _crypto.deriveKeyArgon2id(
      secret: pin,
      salt: salt,
      params: _pinParams,
    );
    final record = jsonEncode({
      'salt': base64Encode(salt),
      'hash': base64Encode(hash),
      'm': _pinParams.memoryKiB,
      'p': _pinParams.parallelism,
      't': _pinParams.iterations,
    });
    await _store.write(_pinHashSlot, record);
  }

  Future<bool> hasPin() async {
    final raw = await _store.read(_pinHashSlot);
    return raw != null && raw.isNotEmpty;
  }

  /// Verifies a candidate PIN in constant time against the stored Argon2id hash.
  Future<bool> verifyPin(String candidatePin) async {
    final raw = await _store.read(_pinHashSlot);
    if (raw == null || raw.isEmpty) return false;

    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final salt = base64Decode(decoded['salt'] as String);
    final expectedHash = base64Decode(decoded['hash'] as String);
    final params = Argon2Params(
      memoryKiB: decoded['m'] as int,
      parallelism: decoded['p'] as int,
      iterations: decoded['t'] as int,
      hashLength: expectedHash.length,
    );

    final actualHash = await _crypto.deriveKeyArgon2id(
      secret: candidatePin,
      salt: salt,
      params: params,
    );
    return CryptoService.constantTimeEquals(expectedHash, actualHash);
  }

  /// Stores a one-way Argon2id verifier for the user's Backup Password so we can
  /// confirm they entered the right password without ever storing the password itself.
  Future<void> setBackupPasswordVerifier(String password) async {
    if (password.length < 8) {
      throw ArgumentError('Backup password must be at least 8 characters.');
    }
    final salt = _crypto.randomBytes(16);
    final hash = await _crypto.deriveKeyArgon2id(
      secret: password,
      salt: salt,
      params: _backupParams,
    );
    final record = jsonEncode({
      'salt': base64Encode(salt),
      'hash': base64Encode(hash),
      'm': _backupParams.memoryKiB,
      'p': _backupParams.parallelism,
      't': _backupParams.iterations,
    });
    await _store.write(_backupVerifierSlot, record);
  }

  Future<bool> hasBackupPasswordConfigured() async {
    final raw = await _store.read(_backupVerifierSlot);
    return raw != null && raw.isNotEmpty;
  }

  Future<bool> verifyBackupPassword(String candidatePassword) async {
    final raw = await _store.read(_backupVerifierSlot);
    if (raw == null || raw.isEmpty) return false;

    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final salt = base64Decode(decoded['salt'] as String);
    final expectedHash = base64Decode(decoded['hash'] as String);
    final params = Argon2Params(
      memoryKiB: decoded['m'] as int,
      parallelism: decoded['p'] as int,
      iterations: decoded['t'] as int,
      hashLength: expectedHash.length,
    );

    final actualHash = await _crypto.deriveKeyArgon2id(
      secret: candidatePassword,
      salt: salt,
      params: params,
    );
    return CryptoService.constantTimeEquals(expectedHash, actualHash);
  }

  Future<bool> isBiometricEnabled() async =>
      (await _store.read(_biometricEnabledSlot)) == 'true';

  Future<void> setBiometricEnabled(bool enabled) =>
      _store.write(_biometricEnabledSlot, enabled ? 'true' : 'false');

  Future<int> getAutoLockSeconds() async {
    final raw = await _store.read(_autoLockSecondsSlot);
    return int.tryParse(raw ?? '') ?? 60;
  }

  Future<void> setAutoLockSeconds(int seconds) =>
      _store.write(_autoLockSecondsSlot, seconds.toString());

  Future<bool> isScreenshotBlocked() async {
    final raw = await _store.read(_screenshotBlockedSlot);
    return raw == null ? true : raw == 'true';
  }

  Future<void> setScreenshotBlocked(bool blocked) =>
      _store.write(_screenshotBlockedSlot, blocked ? 'true' : 'false');

  Future<bool> isOnboardingCompleted() async =>
      (await _store.read(_onboardingDoneSlot)) == 'true';

  Future<void> setOnboardingCompleted(bool completed) =>
      _store.write(_onboardingDoneSlot, completed ? 'true' : 'false');

  static const String _reminderTimeSlot = 'saakhbahi.reminders.preferred_time';

  Future<(int, int)> getReminderTime() async {
    final raw = await _store.read(_reminderTimeSlot);
    if (raw == null || !raw.contains(':')) return (9, 0);
    final parts = raw.split(':');
    return (int.tryParse(parts[0]) ?? 9, int.tryParse(parts[1]) ?? 0);
  }

  Future<void> setReminderTime(int hour, int minute) =>
      _store.write(_reminderTimeSlot, '$hour:$minute');

  static const String _backupFolderSlot = 'saakhbahi.backup.folder_path';
  static const String _autoBackupScheduleSlot = 'saakhbahi.backup.auto_schedule';

  Future<String?> getBackupFolder() => _store.read(_backupFolderSlot);

  Future<void> setBackupFolder(String path) =>
      _store.write(_backupFolderSlot, path);

  Future<String> getAutoBackupSchedule() async =>
      (await _store.read(_autoBackupScheduleSlot)) ?? 'weekly';

  Future<void> setAutoBackupSchedule(String schedule) =>
      _store.write(_autoBackupScheduleSlot, schedule);

  static const String _syncIdentityKeysSlot = 'saakhbahi.sync.identity_keys_v1';

  Future<String?> getSyncIdentityKeysJson() => _store.read(_syncIdentityKeysSlot);

  Future<void> setSyncIdentityKeysJson(String json) =>
      _store.write(_syncIdentityKeysSlot, json);
}
