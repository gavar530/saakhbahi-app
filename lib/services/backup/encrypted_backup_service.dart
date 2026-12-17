import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart' show Value;
import 'package:path/path.dart' as p;

import '../../core/database/app_database.dart';
import '../../core/security/crypto_service.dart';

class BackupCorruptedException implements Exception {
  final String message;
  const BackupCorruptedException(this.message);
  @override
  String toString() => message;
}

class BackupWrongPasswordException implements Exception {
  final String message;
  const BackupWrongPasswordException([
    this.message = 'Incorrect backup password or authentication failed.',
  ]);
  @override
  String toString() => message;
}

class BackupIncompatibleVersionException implements Exception {
  final int backupSchemaVersion;
  final int currentSchemaVersion;
  const BackupIncompatibleVersionException({
    required this.backupSchemaVersion,
    required this.currentSchemaVersion,
  });
  @override
  String toString() =>
      'Backup schema v$backupSchemaVersion is newer than installed app schema v$currentSchemaVersion.';
}

class BackupHeaderInfo {
  final int formatVersion;
  final int schemaVersion;
  final DateTime createdAtUtc;
  final int recordCount;
  final Argon2Params argon2Params;
  final Uint8List salt;
  final String plaintextSha256;

  const BackupHeaderInfo({
    required this.formatVersion,
    required this.schemaVersion,
    required this.createdAtUtc,
    required this.recordCount,
    required this.argon2Params,
    required this.salt,
    required this.plaintextSha256,
  });
}

/// Offline password-protected backup & restore engine for SaakhBahi (.sbak).
///
/// Binary wire format:
/// `[4B magic "SBAK" | 4B big-endian headerLen | UTF-8 header JSON | AES-256-GCM blob]`
///
/// - Key Derivation: Argon2id (64 MiB, 3 iterations, 2 lanes in production) + random 16B salt.
/// - Cipher: AES-256-GCM with header JSON bound as AAD so header tampering is cryptographically rejected.
/// - Integrity: Full SHA-256 checksum verified on decrypted JSON before touching the live DB.
class EncryptedBackupService {
  static const List<int> _magic = [0x53, 0x42, 0x41, 0x4B]; // "SBAK"
  static const int _currentFormatVersion = 1;
  static const int maxAutoBackups = 5;

  final CryptoService _crypto;
  final Argon2Params _kdfParams;

  EncryptedBackupService({
    CryptoService? crypto,
    Argon2Params kdfParams = Argon2Params.productionBackup,
  })  : _crypto = crypto ?? CryptoService(),
        _kdfParams = kdfParams;

  /// Exports a full database snapshot encrypted with [password] to [outputFile].
  Future<File> createEncryptedBackup({
    required AppDatabase db,
    required String password,
    required File outputFile,
  }) async {
    if (password.length < 8) {
      throw ArgumentError('Backup password must be at least 8 characters.');
    }

    final snapshot = await _exportDatabaseSnapshot(db);
    final plaintextBytes = Uint8List.fromList(utf8.encode(jsonEncode(snapshot)));
    final digest = await Sha256().hash(plaintextBytes);
    final sha256Hex =
        CryptoService.bytesToHex(Uint8List.fromList(digest.bytes));

    final salt = _crypto.randomBytes(16);
    final derivedKey = await _crypto.deriveKeyArgon2id(
      secret: password,
      salt: salt,
      params: _kdfParams,
    );

    final recordCount = (snapshot['persons'] as List).length +
        (snapshot['loans'] as List).length +
        (snapshot['payments'] as List).length;

    final headerMap = <String, dynamic>{
      'formatVersion': _currentFormatVersion,
      'schemaVersion': db.schemaVersion,
      'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
      'recordCount': recordCount,
      'salt': base64Encode(salt),
      'kdf': {
        'alg': 'argon2id',
        'm': _kdfParams.memoryKiB,
        'p': _kdfParams.parallelism,
        't': _kdfParams.iterations,
        'len': _kdfParams.hashLength,
      },
      'sha256': sha256Hex,
    };

    final headerBytes = Uint8List.fromList(utf8.encode(jsonEncode(headerMap)));
    final encryptedPayload = await _crypto.encryptAes256Gcm(
      plaintext: plaintextBytes,
      keyBytes: derivedKey,
      aad: headerBytes,
    );

    final headerLenBytes = ByteData(4)..setUint32(0, headerBytes.length, Endian.big);
    final builder = BytesBuilder(copy: false)
      ..add(_magic)
      ..add(headerLenBytes.buffer.asUint8List())
      ..add(headerBytes)
      ..add(encryptedPayload);

    await outputFile.parent.create(recursive: true);
    await outputFile.writeAsBytes(builder.toBytes(), flush: true);
    return outputFile;
  }

  /// Inspects and validates the structural integrity of a `.sbak` file BEFORE restore.
  /// Throws [BackupCorruptedException] if the file is invalid or truncated.
  Future<BackupHeaderInfo> inspectBackupFile(File backupFile) async {
    if (!await backupFile.exists()) {
      throw const BackupCorruptedException('Backup file does not exist.');
    }
    final bytes = await backupFile.readAsBytes();
    final parsed = _parseEnvelope(bytes);
    return parsed.$1;
  }

  /// Verifies password, decrypts, validates SHA-256 checksum, and atomically restores
  /// all records into [db] inside a single transaction.
  Future<BackupHeaderInfo> restoreFromBackup({
    required AppDatabase db,
    required File backupFile,
    required String password,
  }) async {
    if (!await backupFile.exists()) {
      throw const BackupCorruptedException('Backup file does not exist.');
    }

    final bytes = await backupFile.readAsBytes();
    final (header, headerBytes, cipherBlob) = _parseEnvelope(bytes);

    if (header.schemaVersion > db.schemaVersion) {
      throw BackupIncompatibleVersionException(
        backupSchemaVersion: header.schemaVersion,
        currentSchemaVersion: db.schemaVersion,
      );
    }

    final derivedKey = await _crypto.deriveKeyArgon2id(
      secret: password,
      salt: header.salt,
      params: header.argon2Params,
    );

    Uint8List plaintextBytes;
    try {
      plaintextBytes = await _crypto.decryptAes256Gcm(
        encryptedBlob: cipherBlob,
        keyBytes: derivedKey,
        aad: headerBytes,
      );
    } on SecretBoxAuthenticationError {
      throw const BackupWrongPasswordException();
    } on FormatException catch (e) {
      throw BackupCorruptedException('Corrupted encrypted payload: ${e.message}');
    }

    final actualDigest = await Sha256().hash(plaintextBytes);
    final actualSha =
        CryptoService.bytesToHex(Uint8List.fromList(actualDigest.bytes));
    if (actualSha != header.plaintextSha256) {
      throw const BackupCorruptedException(
        'Backup checksum mismatch — file may be corrupted.',
      );
    }

    final Map<String, dynamic> snapshot;
    try {
      snapshot = jsonDecode(utf8.decode(plaintextBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw const BackupCorruptedException('Decrypted backup JSON is malformed.');
    }

    await _importDatabaseSnapshot(db, snapshot);
    return header;
  }

  /// Creates a timestamped auto-backup in [directory] and prunes older auto-backups
  /// so at most [maxAutoBackups] (5) auto-backup files are retained.
  Future<File> runAutoBackupWithRotation({
    required AppDatabase db,
    required String password,
    required Directory directory,
    DateTime? timestamp,
  }) async {
    await directory.create(recursive: true);
    final ts = (timestamp ?? DateTime.now()).millisecondsSinceEpoch;
    final outFile = File(p.join(directory.path, 'saakhbahi_auto_$ts.sbak'));

    await createEncryptedBackup(
      db: db,
      password: password,
      outputFile: outFile,
    );

    await pruneAutoBackups(directory: directory, keepLatest: maxAutoBackups);
    return outFile;
  }

  /// Keeps only the latest [keepLatest] auto-backup files (`saakhbahi_auto_*.sbak`).
  Future<int> pruneAutoBackups({
    required Directory directory,
    int keepLatest = maxAutoBackups,
  }) async {
    if (!await directory.exists()) return 0;
    final autoFiles = directory
        .listSync()
        .whereType<File>()
        .where((f) {
          final name = p.basename(f.path);
          return name.startsWith('saakhbahi_auto_') && name.endsWith('.sbak');
        })
        .toList()
      ..sort((a, b) => p.basename(b.path).compareTo(p.basename(a.path)));

    int deleted = 0;
    if (autoFiles.length > keepLatest) {
      for (final old in autoFiles.sublist(keepLatest)) {
        await old.delete();
        deleted++;
      }
    }
    return deleted;
  }

  (BackupHeaderInfo, Uint8List, Uint8List) _parseEnvelope(Uint8List bytes) {
    if (bytes.length < 16) {
      throw const BackupCorruptedException('Backup file is too small or truncated.');
    }
    for (int i = 0; i < 4; i++) {
      if (bytes[i] != _magic[i]) {
        throw const BackupCorruptedException(
          'Not a valid SaakhBahi (.sbak) backup file.',
        );
      }
    }
    final headerLen =
        ByteData.sublistView(bytes, 4, 8).getUint32(0, Endian.big);
    if (headerLen <= 0 || 8 + headerLen >= bytes.length) {
      throw const BackupCorruptedException('Backup header length is corrupted.');
    }

    final headerBytes = bytes.sublist(8, 8 + headerLen);
    final cipherBlob = bytes.sublist(8 + headerLen);

    try {
      final map = jsonDecode(utf8.decode(headerBytes)) as Map<String, dynamic>;
      final kdf = map['kdf'] as Map<String, dynamic>;
      final info = BackupHeaderInfo(
        formatVersion: map['formatVersion'] as int,
        schemaVersion: map['schemaVersion'] as int,
        createdAtUtc: DateTime.parse(map['createdAtUtc'] as String),
        recordCount: map['recordCount'] as int,
        salt: Uint8List.fromList(base64Decode(map['salt'] as String)),
        plaintextSha256: map['sha256'] as String,
        argon2Params: Argon2Params(
          memoryKiB: kdf['m'] as int,
          parallelism: kdf['p'] as int,
          iterations: kdf['t'] as int,
          hashLength: kdf['len'] as int,
        ),
      );
      if (info.formatVersion != _currentFormatVersion) {
        throw BackupCorruptedException(
          'Unsupported backup format version: ${info.formatVersion}',
        );
      }
      return (info, headerBytes, cipherBlob);
    } on BackupCorruptedException {
      rethrow;
    } catch (_) {
      throw const BackupCorruptedException('Backup header metadata is corrupted.');
    }
  }

  Future<Map<String, dynamic>> _exportDatabaseSnapshot(AppDatabase db) async {
    final profiles = await db.select(db.userProfiles).get();
    final personsList = await db.select(db.persons).get();
    final loansList = await db.select(db.loans).get();
    final paymentsList = await db.select(db.payments).get();
    final remindersList = await db.select(db.reminders).get();
    final peersList = await db.select(db.peers).get();
    final logsList = await db.select(db.auditLogs).get();

    return {
      'user_profile': profiles.map((e) => e.toJson()).toList(),
      'persons': personsList.map((e) => e.toJson()).toList(),
      'loans': loansList.map((e) => e.toJson()).toList(),
      'payments': paymentsList.map((e) => e.toJson()).toList(),
      'reminders': remindersList.map((e) => e.toJson()).toList(),
      'peers': peersList.map((e) => e.toJson()).toList(),
      'audit_log': logsList.map((e) => e.toJson()).toList(),
    };
  }

  Future<void> _importDatabaseSnapshot(
    AppDatabase db,
    Map<String, dynamic> snapshot,
  ) async {
    await db.transaction(() async {
      // Clear tables in reverse foreign-key order
      await db.delete(db.reminders).go();
      await db.delete(db.payments).go();
      await db.delete(db.loans).go();
      await db.delete(db.persons).go();
      await db.delete(db.peers).go();
      await db.delete(db.userProfiles).go();
      await db.delete(db.auditLogs).go();

      for (final raw in (snapshot['user_profile'] as List? ?? const [])) {
        await db.into(db.userProfiles).insert(
              UserProfile.fromJson(raw as Map<String, dynamic>),
            );
      }
      for (final raw in (snapshot['persons'] as List? ?? const [])) {
        await db.into(db.persons).insert(
              Person.fromJson(raw as Map<String, dynamic>),
            );
      }
      for (final raw in (snapshot['loans'] as List? ?? const [])) {
        await db.into(db.loans).insert(
              Loan.fromJson(raw as Map<String, dynamic>),
            );
      }
      for (final raw in (snapshot['payments'] as List? ?? const [])) {
        await db.into(db.payments).insert(
              Payment.fromJson(raw as Map<String, dynamic>),
            );
      }
      for (final raw in (snapshot['reminders'] as List? ?? const [])) {
        await db.into(db.reminders).insert(
              Reminder.fromJson(raw as Map<String, dynamic>),
            );
      }
      for (final raw in (snapshot['peers'] as List? ?? const [])) {
        await db.into(db.peers).insert(
              Peer.fromJson(raw as Map<String, dynamic>),
            );
      }
      for (final raw in (snapshot['audit_log'] as List? ?? const [])) {
        await db.into(db.auditLogs).insert(
              AuditLog.fromJson(raw as Map<String, dynamic>),
            );
      }

      await db.logAudit(
        entityType: 'backup',
        entityId: 0,
        action: 'restore',
        summary: 'Encrypted backup restored successfully',
      );
    });
  }
}
