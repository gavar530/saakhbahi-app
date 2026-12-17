import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saakhbahi/core/security/crypto_service.dart';
import 'package:saakhbahi/core/security/key_manager.dart';
import 'package:saakhbahi/core/security/secure_kv_store.dart';
import 'package:saakhbahi/services/attachments/encrypted_attachment_service.dart';

class _MemStore implements SecureKvStore {
  final Map<String, String> _m = {};
  @override
  Future<void> delete(String key) async => _m.remove(key);
  @override
  Future<String?> read(String key) async => _m[key];
  @override
  Future<void> write(String key, String value) async => _m[key] = value;
}

void main() {
  late Directory tempVault;
  late EncryptedAttachmentService service;

  setUp(() async {
    tempVault = await Directory.systemTemp.createTemp('saakhbahi_vault_test_');
    final km = KeyManager(
      store: _MemStore(),
      pinParams: Argon2Params.fastTest,
      backupParams: Argon2Params.fastTest,
    );
    service = EncryptedAttachmentService(
      keyManager: km,
      vaultDirProvider: () async => tempVault,
    );
  });

  tearDown(() async {
    if (await tempVault.exists()) {
      await tempVault.delete(recursive: true);
    }
  });

  test('encrypts attachment at rest (AES-256-GCM) and verifies SHA-256 on decrypt', () async {
    final secretContent = Uint8List.fromList(utf8.encode('PRIVATE_ID_PROOF_IMAGE_BYTES'));

    final meta = await service.encryptAndStoreBytes(
      plaintextBytes: secretContent,
      entityType: 'loan',
      entityId: 42,
      fileType: AttachmentType.photo,
      originalFileName: 'receipt.jpg',
      mimeType: 'image/jpeg',
    );

    final diskBytes = await File(meta.encryptedFilePath).readAsBytes();
    // Plaintext must NEVER appear on disk
    expect(utf8.decode(diskBytes, allowMalformed: true), isNot(contains('PRIVATE_ID_PROOF')));

    final decrypted = await service.decryptToBytes(
      encryptedFilePath: meta.encryptedFilePath,
      entityType: 'loan',
      entityId: 42,
      fileType: AttachmentType.photo,
      expectedSha256: meta.sha256Checksum,
    );
    expect(decrypted, equals(secretContent));

    // Wrong entity binding (AAD mismatch) must fail authentication
    await expectLater(
      () => service.decryptToBytes(
        encryptedFilePath: meta.encryptedFilePath,
        entityType: 'loan',
        entityId: 99,
        fileType: AttachmentType.photo,
        expectedSha256: meta.sha256Checksum,
      ),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
  });

  test('enforces maximum file size limit for videos (25 MB)', () async {
    final oversized = Uint8List(AttachmentType.video.maxSizeBytes + 1);
    await expectLater(
      () => service.encryptAndStoreBytes(
        plaintextBytes: oversized,
        entityType: 'loan',
        entityId: 1,
        fileType: AttachmentType.video,
        originalFileName: 'huge.mp4',
        mimeType: 'video/mp4',
      ),
      throwsA(isA<AttachmentSizeExceededException>()),
    );
  });
}
