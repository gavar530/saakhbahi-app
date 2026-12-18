import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

/// Hands an already-encrypted `.sbak` backup file to Gmail / Email via the native
/// Android share sheet so the user can email themselves an off-device encrypted copy.
class EmailBackupAdapter {
  static Future<void> shareEncryptedBackupToEmail({
    required File encryptedSbakFile,
    String? userEmail,
  }) async {
    final name = p.basename(encryptedSbakFile.path);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(encryptedSbakFile.path)],
        subject: 'SaakhBahi Encrypted Backup — $name',
        text: userEmail != null && userEmail.isNotEmpty
            ? 'Encrypted SaakhBahi backup (.sbak) for $userEmail. Keep your backup password safe.'
            : 'Encrypted SaakhBahi backup (.sbak). Keep your backup password safe.',
      ),
    );
  }
}
