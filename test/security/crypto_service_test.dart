import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saakhbahi/core/security/crypto_service.dart';

void main() {
  late CryptoService crypto;

  setUp(() {
    crypto = CryptoService();
  });

  group('CryptoService AES-256-GCM', () {
    test('encrypts and decrypts plaintext round-trip with AAD', () async {
      final key = crypto.randomBytes(32);
      final plaintext = Uint8List.fromList(utf8.encode('साखबही गोपनीय रिकॉर्ड ₹10,000'));
      final aad = utf8.encode('attachment:v1');

      final encrypted = await crypto.encryptAes256Gcm(
        plaintext: plaintext,
        keyBytes: key,
        aad: aad,
      );
      expect(encrypted, isNot(equals(plaintext)));

      final decrypted = await crypto.decryptAes256Gcm(
        encryptedBlob: encrypted,
        keyBytes: key,
        aad: aad,
      );
      expect(decrypted, equals(plaintext));
    });

    test('produces distinct ciphertexts for identical plaintext via unique nonces', () async {
      final key = crypto.randomBytes(32);
      final plaintext = Uint8List.fromList(utf8.encode('same-data'));

      final c1 = await crypto.encryptAes256Gcm(plaintext: plaintext, keyBytes: key);
      final c2 = await crypto.encryptAes256Gcm(plaintext: plaintext, keyBytes: key);
      expect(c1, isNot(equals(c2)));
    });

    test('rejects tampered ciphertext or wrong key', () async {
      final key = crypto.randomBytes(32);
      final wrongKey = crypto.randomBytes(32);
      final plaintext = Uint8List.fromList(utf8.encode('ledger-secret'));

      final encrypted = await crypto.encryptAes256Gcm(plaintext: plaintext, keyBytes: key);

      await expectLater(
        () => crypto.decryptAes256Gcm(encryptedBlob: encrypted, keyBytes: wrongKey),
        throwsA(isA<SecretBoxAuthenticationError>()),
      );

      final tampered = Uint8List.fromList(encrypted);
      tampered[tampered.length - 1] ^= 0xFF;
      await expectLater(
        () => crypto.decryptAes256Gcm(encryptedBlob: tampered, keyBytes: key),
        throwsA(isA<SecretBoxAuthenticationError>()),
      );
    });
  });

  group('CryptoService Argon2id & Helpers', () {
    test('derives deterministic 32-byte key for identical password and salt', () async {
      final salt = crypto.randomBytes(16);
      final k1 = await crypto.deriveKeyArgon2id(
        secret: 'MyStrongBackup#2026',
        salt: salt,
        params: Argon2Params.fastTest,
      );
      final k2 = await crypto.deriveKeyArgon2id(
        secret: 'MyStrongBackup#2026',
        salt: salt,
        params: Argon2Params.fastTest,
      );
      final kDifferent = await crypto.deriveKeyArgon2id(
        secret: 'DifferentPassword#2026',
        salt: salt,
        params: Argon2Params.fastTest,
      );

      expect(k1.length, 32);
      expect(CryptoService.constantTimeEquals(k1, k2), isTrue);
      expect(CryptoService.constantTimeEquals(k1, kDifferent), isFalse);
    });

    test('hex round-trip conversion preserves bytes', () {
      final bytes = crypto.randomBytes(32);
      final hex = CryptoService.bytesToHex(bytes);
      expect(hex.length, 64);
      expect(CryptoService.hexToBytes(hex), equals(bytes));
    });
  });
}
