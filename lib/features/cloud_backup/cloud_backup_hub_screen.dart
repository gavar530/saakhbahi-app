import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../services/backup/encrypted_backup_service.dart';
import '../../services/cloud_backup/email_backup_adapter.dart';
import '../../services/cloud_backup/google_drive_backup_adapter.dart';
import '../../services/cloud_backup/self_server_backup_adapter.dart';
import '../../widgets/glass_card/glass_card.dart';

/// Unified Cloud, Email/Gmail, Self-Server & Internal Storage Encrypted Backup Hub.
class CloudBackupHubScreen extends ConsumerStatefulWidget {
  const CloudBackupHubScreen({super.key});

  @override
  ConsumerState<CloudBackupHubScreen> createState() =>
      _CloudBackupHubScreenState();
}

class _CloudBackupHubScreenState extends ConsumerState<CloudBackupHubScreen> {
  final _serverUrlCtrl = TextEditingController();
  final _serverTokenCtrl = TextEditingController();
  final _driveTokenCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  bool _allowLanHttp = false;
  bool _busy = false;

  Future<File?> _createTempEncryptedSbak(bool isHi) async {
    final passCtrl = TextEditingController();
    final pass = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isHi ? 'बैकअप पासवर्ड दर्ज करें' : 'Enter Backup Password'),
        content: TextField(
          controller: passCtrl,
          obscureText: true,
          decoration: InputDecoration(
            labelText: isHi ? 'पासवर्ड (कम से कम 8 अक्षर)' : 'Password (min 8 chars)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(isHi ? 'रद्द करें' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(passCtrl.text),
            child: Text(isHi ? 'आगे बढ़ें' : 'Continue'),
          ),
        ],
      ),
    );
    passCtrl.dispose();
    if (pass == null || pass.length < 8) return null;

    final db = await ref.read(appDatabaseProvider.future);
    final tmp = await getTemporaryDirectory();
    final outFile = File(
      p.join(tmp.path, 'saakhbahi_cloud_${DateTime.now().millisecondsSinceEpoch}.sbak'),
    );
    final service = EncryptedBackupService(crypto: ref.read(cryptoServiceProvider));
    return service.createEncryptedBackup(db: db, password: pass, outputFile: outFile);
  }

  Future<void> _backupToEmail(bool isHi) async {
    setState(() => _busy = true);
    try {
      final file = await _createTempEncryptedSbak(isHi);
      if (file == null) return;
      await EmailBackupAdapter.shareEncryptedBackupToEmail(
        encryptedSbakFile: file,
        userEmail: _emailCtrl.text.trim(),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _backupToSelfServer(bool isHi) async {
    if (_serverUrlCtrl.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final file = await _createTempEncryptedSbak(isHi);
      if (file == null) return;
      final adapter = SelfServerBackupAdapter(
        baseUrl: Uri.parse(_serverUrlCtrl.text.trim()),
        bearerToken: _serverTokenCtrl.text.trim(),
        allowLocalLanHttp: _allowLanHttp,
      );
      final id = await adapter.uploadEncryptedBackup(file);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isHi ? 'सेल्फ सर्वर पर एन्क्रिप्टेड बैकअप अपलोड हुआ: $id' : 'Uploaded to Self-Server: $id',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _backupToGoogleDrive(bool isHi) async {
    if (_driveTokenCtrl.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final file = await _createTempEncryptedSbak(isHi);
      if (file == null) return;
      final adapter = GoogleDriveBackupAdapter(
        accessTokenProvider: () async => _driveTokenCtrl.text.trim(),
      );
      final id = await adapter.uploadEncryptedBackup(file);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isHi ? 'Google Drive पर एन्क्रिप्टेड बैकअप अपलोड हुआ ($id)' : 'Uploaded to Google Drive ($id)',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _serverUrlCtrl.dispose();
    _serverTokenCtrl.dispose();
    _driveTokenCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final isHi = prefs.locale.languageCode == 'hi';

    return Scaffold(
      appBar: AppBar(
        title: Text(isHi ? 'क्लाउड व सेल्फ-सर्वर बैकअप' : 'Cloud & Self-Server Backup'),
      ),
      body: GradientScaffoldBackground(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Row(
                children: [
                  const Icon(Icons.enhanced_encryption, color: SaakhColors.accentTeal),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isHi
                          ? 'सभी बैकअप पहले आपके फोन पर Argon2id + AES-256-GCM से एन्क्रिप्ट होते हैं। केवल जुड़े हुए खाताधारक ही बैकअप में जाते हैं—अन्य फोन कॉन्टैक्ट कभी नहीं।'
                          : 'All backups are encrypted on-device with Argon2id + AES-256-GCM before upload. Unlinked phone contacts are strictly excluded.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isHi ? '1. Gmail / Email बैकअप' : '1. Gmail / Email Encrypted Copy',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _emailCtrl,
                    decoration: InputDecoration(
                      labelText: isHi ? 'आपका ईमेल (वैकल्पिक)' : 'Your Email (Optional)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: _busy ? null : () => _backupToEmail(isHi),
                    icon: const Icon(Icons.email_outlined),
                    label: Text(isHi ? 'Gmail/Email पर .sbak भेजें' : 'Send .sbak via Gmail/Email'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isHi ? '2. Google Drive (appDataFolder)' : '2. Google Drive Backup',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _driveTokenCtrl,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: isHi ? 'Google OAuth Access Token' : 'Google OAuth Access Token',
                    ),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: _busy ? null : () => _backupToGoogleDrive(isHi),
                    icon: const Icon(Icons.cloud_upload_outlined),
                    label: Text(isHi ? 'Google Drive पर अपलोड करें' : 'Upload to Google Drive'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isHi ? '3. सेल्फ-होस्टेड सर्वर (Self-Server HTTPS)' : '3. Self-Hosted Server Backup',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _serverUrlCtrl,
                    decoration: const InputDecoration(
                      labelText: 'https://backup.yourdomain.com/',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _serverTokenCtrl,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: isHi ? 'API / Bearer टोकन' : 'Bearer Token',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      isHi ? 'लोकल Wi-Fi LAN पर HTTP की अनुमति दें' : 'Allow HTTP on local Wi-Fi LAN only',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    value: _allowLanHttp,
                    onChanged: (v) => setState(() => _allowLanHttp = v),
                  ),
                  ElevatedButton.icon(
                    onPressed: _busy ? null : () => _backupToSelfServer(isHi),
                    icon: const Icon(Icons.dns_outlined),
                    label: Text(isHi ? 'सेल्फ सर्वर पर अपलोड करें' : 'Upload to Self-Server'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
