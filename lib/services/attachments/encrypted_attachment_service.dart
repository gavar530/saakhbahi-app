import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/security/crypto_service.dart';
import '../../core/security/key_manager.dart';

enum AttachmentType {
  photo('photo', 10 * 1024 * 1024), // 10 MB
  video('video', 25 * 1024 * 1024), // 25 MB limit for smooth low-RAM handling
  audio('audio', 10 * 1024 * 1024), // 10 MB
  document('document', 15 * 1024 * 1024), // 15 MB
  signature('signature', 2 * 1024 * 1024); // 2 MB

  final String dbValue;
  final int maxSizeBytes;

  const AttachmentType(this.dbValue, this.maxSizeBytes);

  static AttachmentType fromDb(String value) {
    return AttachmentType.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => AttachmentType.document,
    );
  }
}

class AttachmentSizeExceededException implements Exception {
  final int actualBytes;
  final int maxBytes;

  const AttachmentSizeExceededException({
    required this.actualBytes,
    required this.maxBytes,
  });

  @override
  String toString() {
    final actualMb = (actualBytes / (1024 * 1024)).toStringAsFixed(1);
    final maxMb = (maxBytes / (1024 * 1024)).toStringAsFixed(0);
    return 'File size ($actualMb MB) exceeds maximum allowed ($maxMb MB).';
  }
}

class EncryptedAttachmentMetadata {
  final String encryptedFilePath;
  final String originalFileName;
  final String mimeType;
  final int sizeBytes;
  final String sha256Checksum;

  const EncryptedAttachmentMetadata({
    required this.encryptedFilePath,
    required this.originalFileName,
    required this.mimeType,
    required this.sizeBytes,
    required this.sha256Checksum,
  });
}

/// Encrypts every photo, video, audio note, document, and digital signature
/// at rest using AES-256-GCM (key stored in Android Keystore) + SHA-256 integrity.
class EncryptedAttachmentService {
  final KeyManager _keyManager;
  final CryptoService _crypto;
  final Future<Directory> Function()? _vaultDirProvider;

  EncryptedAttachmentService({
    required KeyManager keyManager,
    CryptoService? crypto,
    Future<Directory> Function()? vaultDirProvider,
  })  : _keyManager = keyManager,
        _crypto = crypto ?? CryptoService(),
        _vaultDirProvider = vaultDirProvider;

  Future<Directory> _resolveVaultDir() async {
    if (_vaultDirProvider != null) {
      final dir = await _vaultDirProvider!();
      if (!await dir.exists()) await dir.create(recursive: true);
      return dir;
    }
    final appDir = await getApplicationDocumentsDirectory();
    final vault = Directory(p.join(appDir.path, 'encrypted_vault'));
    if (!await vault.exists()) {
      await vault.create(recursive: true);
    }
    return vault;
  }

  List<int> _buildAad({
    required String entityType,
    required int entityId,
    required AttachmentType fileType,
  }) {
    return utf8.encode('saakhbahi:att:v1:$entityType:$entityId:${fileType.dbValue}');
  }

  /// Encrypts raw [plaintextBytes] into the private encrypted vault.
  /// Enforces per-type file size limits and computes SHA-256 checksum.
  Future<EncryptedAttachmentMetadata> encryptAndStoreBytes({
    required Uint8List plaintextBytes,
    required String entityType,
    required int entityId,
    required AttachmentType fileType,
    required String originalFileName,
    required String mimeType,
  }) async {
    if (plaintextBytes.length > fileType.maxSizeBytes) {
      throw AttachmentSizeExceededException(
        actualBytes: plaintextBytes.length,
        maxBytes: fileType.maxSizeBytes,
      );
    }

    final digest = await Sha256().hash(plaintextBytes);
    final checksumHex = CryptoService.bytesToHex(Uint8List.fromList(digest.bytes));

    final masterKey = await _keyManager.getOrCreateAttachmentKey();
    final aad = _buildAad(
      entityType: entityType,
      entityId: entityId,
      fileType: fileType,
    );
    final cipherBlob = await _crypto.encryptAes256Gcm(
      plaintext: plaintextBytes,
      keyBytes: masterKey,
      aad: aad,
    );

    final vaultDir = await _resolveVaultDir();
    final randomId = CryptoService.bytesToHex(_crypto.randomBytes(12));
    final encryptedFile = File(p.join(vaultDir.path, 'att_$randomId.sba'));
    await encryptedFile.writeAsBytes(cipherBlob, flush: true);

    return EncryptedAttachmentMetadata(
      encryptedFilePath: encryptedFile.path,
      originalFileName: originalFileName,
      mimeType: mimeType,
      sizeBytes: plaintextBytes.length,
      sha256Checksum: checksumHex,
    );
  }

  /// Encrypts an existing source [file] into the vault and optionally deletes the temp source.
  Future<EncryptedAttachmentMetadata> encryptAndStoreFile({
    required File sourceFile,
    required String entityType,
    required int entityId,
    required AttachmentType fileType,
    required String mimeType,
    bool deleteSourceAfterEncrypt = false,
  }) async {
    final size = await sourceFile.length();
    if (size > fileType.maxSizeBytes) {
      throw AttachmentSizeExceededException(
        actualBytes: size,
        maxBytes: fileType.maxSizeBytes,
      );
    }

    final bytes = await sourceFile.readAsBytes();
    final meta = await encryptAndStoreBytes(
      plaintextBytes: bytes,
      entityType: entityType,
      entityId: entityId,
      fileType: fileType,
      originalFileName: p.basename(sourceFile.path),
      mimeType: mimeType,
    );

    if (deleteSourceAfterEncrypt && await sourceFile.exists()) {
      await sourceFile.delete();
    }
    return meta;
  }

  /// Decrypts an attachment from disk and verifies both AES-GCM authentication tag
  /// and stored SHA-256 checksum.
  Future<Uint8List> decryptToBytes({
    required String encryptedFilePath,
    required String entityType,
    required int entityId,
    required AttachmentType fileType,
    required String expectedSha256,
  }) async {
    final file = File(encryptedFilePath);
    if (!await file.exists()) {
      throw FileSystemException('Encrypted attachment missing', encryptedFilePath);
    }

    final cipherBlob = await file.readAsBytes();
    final masterKey = await _keyManager.getOrCreateAttachmentKey();
    final aad = _buildAad(
      entityType: entityType,
      entityId: entityId,
      fileType: fileType,
    );

    final plaintext = await _crypto.decryptAes256Gcm(
      encryptedBlob: cipherBlob,
      keyBytes: masterKey,
      aad: aad,
    );

    final actualDigest = await Sha256().hash(plaintext);
    final actualHex =
        CryptoService.bytesToHex(Uint8List.fromList(actualDigest.bytes));
    if (actualHex != expectedSha256) {
      throw const FormatException('Attachment integrity check (SHA-256) failed.');
    }
    return plaintext;
  }

  /// Permanently removes an encrypted attachment file from disk.
  Future<void> deleteEncryptedFile(String encryptedFilePath) async {
    final file = File(encryptedFilePath);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
