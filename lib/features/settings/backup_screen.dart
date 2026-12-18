import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/backup/encrypted_backup_service.dart';
import '../../widgets/glass_card/glass_card.dart';

final backupServiceProvider = Provider<EncryptedBackupService>((ref) {
  return EncryptedBackupService(crypto: ref.watch(cryptoServiceProvider));
});

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  String? _backupFolder;
  String _autoSchedule = 'weekly'; // 'off', 'daily', 'weekly'
  bool _busy = false;
  List<File> _existingBackups = [];

  @override
  void initState() {
    super.initState();
    _loadBackupSettings();
  }

  Future<void> _loadBackupSettings() async {
    final km = ref.read(keyManagerProvider);
    var folder = await km.getBackupFolder();
    final schedule = await km.getAutoBackupSchedule();

    if (folder == null || folder.isEmpty) {
      final appDir = await getApplicationDocumentsDirectory();
      folder = p.join(appDir.path, 'saakhbahi_backups');
    }

    final dir = Directory(folder);
    final files = <File>[];
    if (await dir.exists()) {
      files.addAll(
        dir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.sbak'))
            .toList()
          ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync())),
      );
    }

    if (!mounted) return;
    setState(() {
      _backupFolder = folder;
      _autoSchedule = schedule;
      _existingBackups = files;
    });
  }

  Future<void> _chooseFolder() async {
    final selected = await FilePicker.getDirectoryPath();
    if (selected == null) return;
    await ref.read(keyManagerProvider).setBackupFolder(selected);
    await _loadBackupSettings();
  }

  Future<String?> _promptForPassword({required String title}) async {
    final l10n = AppLocalizations.of(context);
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          decoration: InputDecoration(labelText: l10n.backupPasswordLabel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: Text(l10n.cancelBtn),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: Text(l10n.continueBtn),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return result;
  }

  Future<void> _createBackupNow() async {
    final l10n = AppLocalizations.of(context);
    final password = await _promptForPassword(title: l10n.createBackupBtn);
    if (password == null || password.length < 8) {
      if (password != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.backupPasswordTooShort)),
        );
      }
      return;
    }

    setState(() => _busy = true);
    try {
      final db = await ref.read(appDatabaseProvider.future);
      final service = ref.read(backupServiceProvider);
      final dir = Directory(_backupFolder!);
      final created = await service.runAutoBackupWithRotation(
        db: db,
        password: password,
        directory: dir,
      );
      await _loadBackupSettings();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${l10n.backupCreatedMsg}: ${p.basename(created.path)}'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreFromFile() async {
    final l10n = AppLocalizations.of(context);
    final picked = await FilePicker.pickFiles(type: FileType.any);
    final path = (picked?.isNotEmpty ?? false) ? picked!.first.path : null;
    if (path == null) return;

    final file = File(path);
    final service = ref.read(backupServiceProvider);

    // 1. Verify structural integrity BEFORE asking for password
    try {
      await service.inspectBackupFile(file);
    } on BackupCorruptedException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${l10n.backupCorruptedError}: ${e.message}')),
        );
      }
      return;
    }

    if (!mounted) return;
    final password = await _promptForPassword(title: l10n.restoreBackupBtn);
    if (password == null || password.isEmpty) return;

    setState(() => _busy = true);
    try {
      final db = await ref.read(appDatabaseProvider.future);
      final info = await service.restoreFromBackup(
        db: db,
        backupFile: file,
        password: password,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${l10n.backupRestoredMsg} (${info.recordCount})',
            ),
          ),
        );
      }
    } on BackupWrongPasswordException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.backupWrongPasswordError)),
        );
      }
    } on BackupCorruptedException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${l10n.backupCorruptedError}: ${e.message}')),
        );
      }
    } on BackupIncompatibleVersionException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.backupScreenTitle)),
      body: GradientScaffoldBackground(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.sd_storage_outlined,
                      color: SaakhColors.giveOrange),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.offDeviceCopyReminder,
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
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.folder_outlined,
                        color: SaakhColors.accentTeal),
                    title: Text(l10n.backupFolderLabel),
                    subtitle: Text(
                      _backupFolder ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: TextButton(
                      onPressed: _chooseFolder,
                      child: Text(l10n.changeBtn),
                    ),
                  ),
                  const Divider(),
                  DropdownButtonFormField<String>(
                    initialValue: _autoSchedule,
                    decoration: InputDecoration(
                      labelText: l10n.autoBackupScheduleLabel,
                    ),
                    items: [
                      DropdownMenuItem(value: 'off', child: Text(l10n.autoBackupOff)),
                      DropdownMenuItem(value: 'daily', child: Text(l10n.autoBackupDaily)),
                      DropdownMenuItem(value: 'weekly', child: Text(l10n.autoBackupWeekly)),
                    ],
                    onChanged: (v) async {
                      if (v == null) return;
                      await ref
                          .read(keyManagerProvider)
                          .setAutoBackupSchedule(v);
                      setState(() => _autoSchedule = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.backupRetentionInfo,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _busy ? null : _createBackupNow,
                    icon: const Icon(Icons.enhanced_encryption_outlined),
                    label: Text(l10n.createBackupBtn),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _restoreFromFile,
                    icon: const Icon(Icons.restore_outlined),
                    label: Text(l10n.restoreBackupBtn),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.savedBackupsTitle,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            if (_existingBackups.isEmpty)
              GlassCard(
                lowRamMode: prefs.lowRamMode,
                child: Text(l10n.noBackupsYet, textAlign: TextAlign.center),
              )
            else
              ..._existingBackups.map((file) {
                final stat = file.statSync();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GlassCard(
                    lowRamMode: prefs.lowRamMode,
                    padding: const EdgeInsets.all(12),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.lock_clock_outlined,
                          color: SaakhColors.accentTeal),
                      title: Text(p.basename(file.path)),
                      subtitle: Text(
                        '${DateFormat('dd MMM yyyy, hh:mm a').format(stat.modified)} • ${(stat.size / 1024).toStringAsFixed(1)} KB',
                      ),
                      trailing: IconButton(
                        tooltip: 'Share Copy',
                        icon: const Icon(Icons.share_outlined),
                        onPressed: () {
                          SharePlus.instance.share(
                            ShareParams(
                              files: [XFile(file.path)],
                              subject: 'SaakhBahi Encrypted Backup (.sbak)',
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
