import 'dart:io';

enum BackupDestinationType {
  internalStorage,
  googleDrive,
  emailGmail,
  selfServer,
}

class BackupRemoteItem {
  final String id;
  final String fileName;
  final DateTime? modifiedAt;
  final int? sizeBytes;

  const BackupRemoteItem({
    required this.id,
    required this.fileName,
    this.modifiedAt,
    this.sizeBytes,
  });
}

/// Pluggable contract for all encrypted `.sbak` backup destinations.
/// Every destination ONLY receives client-side Argon2id + AES-256-GCM encrypted `.sbak` files.
abstract class BackupDestinationAdapter {
  BackupDestinationType get type;
  Future<String> uploadEncryptedBackup(File encryptedSbakFile);
  Future<List<BackupRemoteItem>> listBackups();
  Future<File> downloadBackup(String remoteId, File targetFile);
}
