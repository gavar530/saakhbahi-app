import 'package:flutter_test/flutter_test.dart';
import 'package:saakhbahi/core/security/crypto_service.dart';
import 'package:saakhbahi/core/security/key_manager.dart';
import 'package:saakhbahi/core/security/secure_kv_store.dart';

class InMemorySecureKvStore implements SecureKvStore {
  final Map<String, String> _data = {};

  @override
  Future<void> delete(String key) async => _data.remove(key);

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async => _data[key] = value;
}

void main() {
  late InMemorySecureKvStore store;
  late KeyManager keyManager;

  setUp(() {
    store = InMemorySecureKvStore();
    keyManager = KeyManager(
      store: store,
      pinParams: Argon2Params.fastTest,
      backupParams: Argon2Params.fastTest,
    );
  });

  test('generates and persists a stable 256-bit DB encryption key', () async {
    final key1 = await keyManager.getOrCreateDatabaseKeyHex();
    final key2 = await keyManager.getOrCreateDatabaseKeyHex();

    expect(key1.length, 64);
    expect(key2, equals(key1));
  });

  test('stores PIN as salted Argon2id hash and verifies correctly', () async {
    await keyManager.setPin('4829');
    expect(await keyManager.hasPin(), isTrue);
    expect(await keyManager.verifyPin('4829'), isTrue);
    expect(await keyManager.verifyPin('0000'), isFalse);
  });

  test('rejects invalid PIN format', () async {
    await expectLater(() => keyManager.setPin('12'), throwsArgumentError);
    await expectLater(() => keyManager.setPin('abcd'), throwsArgumentError);
  });

  test('stores and verifies backup password without saving plaintext', () async {
    await keyManager.setBackupPasswordVerifier('Saakh@Safe2026');
    expect(await keyManager.hasBackupPasswordConfigured(), isTrue);
    expect(await keyManager.verifyBackupPassword('Saakh@Safe2026'), isTrue);
    expect(await keyManager.verifyBackupPassword('WrongPass123'), isFalse);
  });

  test('persists auto-lock, biometric, and screenshot security preferences', () async {
    expect(await keyManager.isScreenshotBlocked(), isTrue);
    await keyManager.setScreenshotBlocked(false);
    expect(await keyManager.isScreenshotBlocked(), isFalse);

    await keyManager.setAutoLockSeconds(300);
    expect(await keyManager.getAutoLockSeconds(), 300);

    await keyManager.setBiometricEnabled(true);
    expect(await keyManager.isBiometricEnabled(), isTrue);
  });
}
