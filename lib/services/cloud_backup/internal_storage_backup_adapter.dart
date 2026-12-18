import 'dart:io';

import 'package:path/path.dart' as p;

import 'backup_destination_adapter.dart';

class InternalStorageBackupAdapter implements BackupDestinationAdapter {
  final Directory targetDir;

  InternalStorageBackupAdapter({required this.targetDir});

  @override
  BackupDestinationType get type => BackupDestinationType.internalStorage;

  @override
  Future<String> uploadEncryptedBackup(File encryptedSbakFile) async {
    await targetDir.create(recursive: true);
    final dest = File(p.join(targetDir.path, p.basename(encryptedSbakFile.path)));
    if (dest.path != encryptedSbakFile.path) {
      await encryptedSbakFile.copy(dest.path);
    }
    return dest.path;
  }

  @override
  Future<List<BackupRemoteItem>> listBackups() async {
    if (!await targetDir.exists()) return const [];
    final files = targetDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.sbak'))
        .toList()
      ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    return files
        .map(
          (f) => BackupRemoteItem(
            id: f.path,
            fileName: p.basename(f.path),
            modifiedAt: f.lastModifiedSync(),
            sizeBytes: f.lengthSync(),
          ),
        )
        .toList();
  }

  @override
  Future<File> downloadBackup(String remoteId, File targetFile) async {
    final src = File(remoteId);
    if (!await src.exists()) {
      throw FileSystemException('Local backup not found', remoteId);
    }
    return src.copy(targetFile.path);
  }
}
