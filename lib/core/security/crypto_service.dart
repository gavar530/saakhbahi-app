import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Parameters for Argon2id password/PIN key derivation.
class Argon2Params {
  final int memoryKiB;
  final int parallelism;
  final int iterations;
  final int hashLength;

  const Argon2Params({
    required this.memoryKiB,
    required this.parallelism,
    required this.iterations,
    this.hashLength = 32,
  });

  /// Production parameters for backup encryption (64 MiB, 3 iterations, 2 lanes).
  static const Argon2Params productionBackup = Argon2Params(
    memoryKiB: 65536,
    parallelism: 2,
    iterations: 3,
    hashLength: 32,
  );

  /// Production parameters for interactive PIN verification on budget Android phones (16 MiB).
  static const Argon2Params productionPin = Argon2Params(
    memoryKiB: 16384,
    parallelism: 1,
    iterations: 2,
    hashLength: 32,
  );

  /// Lightweight parameters strictly for fast unit tests.
  static const Argon2Params fastTest = Argon2Params(
    memoryKiB: 64,
    parallelism: 1,
    iterations: 1,
    hashLength: 32,
  );
}

/// Real cryptographic primitives for SaakhBahi:
/// - AES-256-GCM authenticated encryption (for attachments, backups, and .sbahi payloads)
/// - Argon2id memory-hard KDF (for PIN verification and backup password key derivation)
/// - Constant-time byte comparison to prevent timing side-channels
class CryptoService {
  static const int _formatVersion = 1;
  static const int _nonceLength = 12;
  static const int _macLength = 16;

  final AesGcm _aesGcm;
  final Random _secureRandom;

  CryptoService({AesGcm? aesGcm, Random? secureRandom})
      : _aesGcm = aesGcm ?? AesGcm.with256bits(),
        _secureRandom = secureRandom ?? Random.secure();

  /// Generates [length] cryptographically secure random bytes.
  Uint8List randomBytes(int length) {
    final bytes = Uint8List(length);
    for (int i = 0; i < length; i++) {
      bytes[i] = _secureRandom.nextInt(256);
    }
    return bytes;
  }

  /// Encrypts [plaintext] using AES-256-GCM with a fresh random 96-bit nonce.
  /// Output wire format: `[version(1B) | nonce(12B) | ciphertext | mac(16B)]`.
  Future<Uint8List> encryptAes256Gcm({
    required Uint8List plaintext,
    required Uint8List keyBytes,
    List<int> aad = const <int>[],
  }) async {
    if (keyBytes.length != 32) {
      throw ArgumentError.value(
        keyBytes.length,
        'keyBytes',
        'AES-256-GCM requires a 32-byte key.',
      );
    }

    final nonce = randomBytes(_nonceLength);
    final secretKey = SecretKey(keyBytes);
    final secretBox = await _aesGcm.encrypt(
      plaintext,
      secretKey: secretKey,
      nonce: nonce,
      aad: aad,
    );

    final output = BytesBuilder(copy: false)
      ..addByte(_formatVersion)
      ..add(secretBox.nonce)
      ..add(secretBox.cipherText)
      ..add(secretBox.mac.bytes);
    return output.toBytes();
  }

  /// Decrypts and authenticates an AES-256-GCM blob produced by [encryptAes256Gcm].
  /// Throws [SecretBoxAuthenticationError] if the key, AAD, or ciphertext is invalid/tampered.
  Future<Uint8List> decryptAes256Gcm({
    required Uint8List encryptedBlob,
    required Uint8List keyBytes,
    List<int> aad = const <int>[],
  }) async {
    if (keyBytes.length != 32) {
      throw ArgumentError.value(
        keyBytes.length,
        'keyBytes',
        'AES-256-GCM requires a 32-byte key.',
      );
    }
    const minLen = 1 + _nonceLength + _macLength;
    if (encryptedBlob.length < minLen) {
      throw const FormatException('Encrypted payload is truncated or corrupted.');
    }
    final version = encryptedBlob[0];
    if (version != _formatVersion) {
      throw FormatException('Unsupported encryption format version: $version');
    }

    final nonce = encryptedBlob.sublist(1, 1 + _nonceLength);
    final macStart = encryptedBlob.length - _macLength;
    final cipherText = encryptedBlob.sublist(1 + _nonceLength, macStart);
    final macBytes = encryptedBlob.sublist(macStart);

    final secretBox = SecretBox(
      cipherText,
      nonce: nonce,
      mac: Mac(macBytes),
    );
    final decrypted = await _aesGcm.decrypt(
      secretBox,
      secretKey: SecretKey(keyBytes),
      aad: aad,
    );
    return Uint8List.fromList(decrypted);
  }

  /// Derives a fixed-length key from [secret] and [salt] using Argon2id.
  Future<Uint8List> deriveKeyArgon2id({
    required String secret,
    required Uint8List salt,
    Argon2Params params = Argon2Params.productionPin,
  }) async {
    if (salt.length < 16) {
      throw ArgumentError('Salt must be at least 16 bytes.');
    }
    final algorithm = Argon2id(
      memory: params.memoryKiB,
      parallelism: params.parallelism,
      iterations: params.iterations,
      hashLength: params.hashLength,
    );
    final secretKey = await algorithm.deriveKey(
      secretKey: SecretKey(utf8.encode(secret)),
      nonce: salt,
    );
    final bytes = await secretKey.extractBytes();
    return Uint8List.fromList(bytes);
  }

  /// Constant-time comparison for secret hashes/MACs.
  static bool constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  /// Converts bytes to lowercase hexadecimal string (used for SQLite3MultipleCiphers raw key pragma).
  static String bytesToHex(Uint8List bytes) {
    final buffer = StringBuffer();
    for (final byte in bytes) {
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  /// Converts a lowercase/uppercase hex string back to bytes.
  static Uint8List hexToBytes(String hex) {
    if (hex.length.isOdd) {
      throw const FormatException('Hex string must have an even length.');
    }
    final out = Uint8List(hex.length ~/ 2);
    for (int i = 0; i < out.length; i++) {
      out[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }
}
