import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import 'backup_destination_adapter.dart';

/// Uploads and restores client-side encrypted `.sbak` files in Google Drive's
/// private `appDataFolder` via Google Drive REST API v3.
/// Google Drive ONLY ever receives encrypted ciphertext — never plaintext ledger data.
class GoogleDriveBackupAdapter implements BackupDestinationAdapter {
  final Future<String> Function() accessTokenProvider;
  final http.Client _client;

  GoogleDriveBackupAdapter({
    required this.accessTokenProvider,
    http.Client? client,
  }) : _client = client ?? http.Client();

  @override
  BackupDestinationType get type => BackupDestinationType.googleDrive;

  @override
  Future<String> uploadEncryptedBackup(File encryptedSbakFile) async {
    final token = await accessTokenProvider();
    final fileName = p.basename(encryptedSbakFile.path);
    final fileBytes = await encryptedSbakFile.readAsBytes();

    final boundary = 'saakhbahi_${DateTime.now().millisecondsSinceEpoch}';
    final metadata = jsonEncode({
      'name': fileName,
      'parents': ['appDataFolder'],
      'mimeType': 'application/octet-stream',
    });

    final body = <int>[
      ...utf8.encode('--$boundary\r\n'),
      ...utf8.encode('Content-Type: application/json; charset=UTF-8\r\n\r\n'),
      ...utf8.encode('$metadata\r\n'),
      ...utf8.encode('--$boundary\r\n'),
      ...utf8.encode('Content-Type: application/octet-stream\r\n\r\n'),
      ...fileBytes,
      ...utf8.encode('\r\n--$boundary--\r\n'),
    ];

    final uri = Uri.parse(
      'https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart',
    );
    final response = await _client
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'multipart/related; boundary=$boundary',
          },
          body: body,
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'Google Drive upload failed (${response.statusCode})',
        uri: uri,
      );
    }
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    return (json['id'] as String?) ?? fileName;
  }

  @override
  Future<List<BackupRemoteItem>> listBackups() async {
    final token = await accessTokenProvider();
    final uri = Uri.https('www.googleapis.com', '/drive/v3/files', {
      'spaces': 'appDataFolder',
      'fields': 'files(id,name,modifiedTime,size)',
      'orderBy': 'modifiedTime desc',
      'pageSize': '10',
    });
    final response = await _client
        .get(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException('Google Drive list failed (${response.statusCode})', uri: uri);
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final files = (data['files'] as List? ?? const []);
    return files.map((raw) {
      final m = raw as Map<String, dynamic>;
      return BackupRemoteItem(
        id: m['id'] as String,
        fileName: m['name'] as String,
        modifiedAt: m['modifiedTime'] != null
            ? DateTime.tryParse(m['modifiedTime'] as String)
            : null,
        sizeBytes: m['size'] != null ? int.tryParse('${m['size']}') : null,
      );
    }).toList();
  }

  @override
  Future<File> downloadBackup(String remoteId, File targetFile) async {
    final token = await accessTokenProvider();
    final uri = Uri.https(
      'www.googleapis.com',
      '/drive/v3/files/$remoteId',
      {'alt': 'media'},
    );
    final response = await _client
        .get(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 30));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException('Google Drive download failed (${response.statusCode})', uri: uri);
    }
    await targetFile.parent.create(recursive: true);
    await targetFile.writeAsBytes(response.bodyBytes, flush: true);
    return targetFile;
  }
}
