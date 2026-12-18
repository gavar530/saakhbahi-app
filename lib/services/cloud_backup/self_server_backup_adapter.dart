import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import 'backup_destination_adapter.dart';

/// Connects SaakhBahi to a user's own Self-Hosted Backup Server (HTTPS REST/WebDAV).
/// Enforces HTTPS by default (only permits plain HTTP on explicit local LAN IPs).
class SelfServerBackupAdapter implements BackupDestinationAdapter {
  final Uri baseUrl;
  final String? bearerToken;
  final bool allowLocalLanHttp;
  final http.Client _client;

  SelfServerBackupAdapter({
    required this.baseUrl,
    this.bearerToken,
    this.allowLocalLanHttp = false,
    http.Client? client,
  }) : _client = client ?? http.Client() {
    if (baseUrl.scheme != 'https') {
      final isLan = baseUrl.host.startsWith('192.168.') ||
          baseUrl.host.startsWith('10.') ||
          baseUrl.host == 'localhost' ||
          baseUrl.host == '127.0.0.1';
      if (!(allowLocalLanHttp && isLan)) {
        throw ArgumentError(
          'Self-server backup requires HTTPS (or local LAN with explicit opt-in).',
        );
      }
    }
  }

  @override
  BackupDestinationType get type => BackupDestinationType.selfServer;

  Map<String, String> _headers({String? contentType}) => {
        if (bearerToken != null && bearerToken!.isNotEmpty)
          'Authorization': 'Bearer $bearerToken',
        if (contentType != null) 'Content-Type': contentType,
      };

  @override
  Future<String> uploadEncryptedBackup(File encryptedSbakFile) async {
    final fileName = p.basename(encryptedSbakFile.path);
    final uri = baseUrl.resolve('backups/$fileName');
    final bytes = await encryptedSbakFile.readAsBytes();
    final response = await _client
        .put(
          uri,
          headers: _headers(contentType: 'application/octet-stream'),
          body: bytes,
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'Self-server upload failed (${response.statusCode})',
        uri: uri,
      );
    }
    return fileName;
  }

  @override
  Future<List<BackupRemoteItem>> listBackups() async {
    final uri = baseUrl.resolve('backups');
    final response = await _client
        .get(uri, headers: _headers())
        .timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException('Self-server list failed (${response.statusCode})', uri: uri);
    }
    final list = jsonDecode(response.body) as List;
    return list.map((raw) {
      final m = raw as Map<String, dynamic>;
      return BackupRemoteItem(
        id: m['name'] as String,
        fileName: m['name'] as String,
        sizeBytes: m['size'] as int?,
      );
    }).toList();
  }

  @override
  Future<File> downloadBackup(String remoteId, File targetFile) async {
    final uri = baseUrl.resolve('backups/$remoteId');
    final response = await _client
        .get(uri, headers: _headers())
        .timeout(const Duration(seconds: 30));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException('Self-server download failed (${response.statusCode})', uri: uri);
    }
    await targetFile.parent.create(recursive: true);
    await targetFile.writeAsBytes(response.bodyBytes, flush: true);
    return targetFile;
  }
}
