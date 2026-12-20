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

const _validSchedules = {'off', 'daily', 'weekly'};
final _dateFmt = DateFormat('dd MMM yyyy, hh:mm a');

enum _Action { restore, share, delete }

class _BackupItem {
  const _BackupItem(this.file, this.modified, this.size);
  final File file;
  final DateTime modified;
  final int size;
}

String _t(BuildContext c, String hi, String en) =>
    Localizations.localeOf(c).languageCode == 'hi' ? hi : en;

String _fmtSize(int b) => b < 1048576
    ? '${(b / 1024).toStringAsFixed(1)} KB'
    : '${(b / 1048576).toStringAsFixed(1)} MB';

/// Password dialog. Owns its controllers (fixes "used after dispose" crash).
class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.title, this.confirm = false});
  final String title;
  final bool confirm;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  bool _hide = true;
  String? _error;

  @override
  void dispose() {
    _pw.dispose();
    _pw2.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    if (widget.confirm) {
      if (_pw.text.length < 8) {
        setState(() => _error = l10n.backupPasswordTooShort);
        return;
      }
      if (_pw.text != _pw2.text) {
        setState(() => _error = _t(context, 'पासवर्ड मेल नहीं खाते',
            'Passwords do not match'));
        return;
      }
    } else if (_pw.text.isEmpty) {
      return;
    }
    Navigator.of(context).pop(_pw.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _pw,
              obscureText: _hide,
              autofocus: true,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction:
                  widget.confirm ? TextInputAction.next : TextInputAction.done,
              onSubmitted: widget.confirm ? null : (_) => _submit(),
              decoration: InputDecoration(
                labelText: l10n.backupPasswordLabel,
                suffixIcon: IconButton(
                  icon: Icon(_hide
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _hide = !_hide),
                ),
              ),
            ),
            if (widget.confirm) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _pw2,
                obscureText: _hide,
                autocorrect: false,
                enableSuggestions: false,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: _t(context, 'पासवर्ड फिर से लिखें',
                      'Confirm password'),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _t(context, 'पासवर्ड भूल गए तो बैकअप नहीं खुलेगा।',
                    'If you forget this password, the backup cannot be opened.'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancelBtn),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.continueBtn)),
      ],
    );
  }
}

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  String? _folder;
  String _schedule = 'weekly';
  bool _busy = false;
  List<_BackupItem> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _load() async {
    try {
      final km = ref.read(keyManagerProvider);
      var folder = await km.getBackupFolder();
      var schedule = await km.getAutoBackupSchedule();
      // Unknown saved value would crash the dropdown.
      if (!_validSchedules.contains(schedule)) schedule = 'weekly';

      if (folder == null || folder.isEmpty) {
        final appDir = await getApplicationDocumentsDirectory();
        folder = p.join(appDir.path, 'saakhbahi_backups');
      }

      final items = <_BackupItem>[];
      final dir = Directory(folder);
      if (await dir.exists()) {
        await for (final e in dir.list()) {
          if (e is File && e.path.toLowerCase().endsWith('.sbak')) {
            final s = await e.stat();
            items.add(_BackupItem(e, s.modified, s.size));
          }
        }
        items.sort((a, b) => b.modified.compareTo(a.modified));
      }

      if (!mounted) return;
      setState(() {
        _folder = folder;
        _schedule = schedule;
        _items = items;
      });
    } catch (e) {
      _toast(e.toString());
    }
  }

  Future<void> _run(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
    } catch (e) {
      _toast(e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseFolder() async {
    try {
      final selected = await FilePicker.getDirectoryPath();
      if (selected == null) return;
      await ref.read(keyManagerProvider).setBackupFolder(selected);
      await _load();
    } catch (e) {
      _toast(e.toString());
    }
  }

  Future<void> _setSchedule(String? v) async {
    if (v == null || v == _schedule) return;
    try {
      await ref.read(keyManagerProvider).setAutoBackupSchedule(v);
      if (mounted) setState(() => _schedule = v);
    } catch (e) {
      _toast(e.toString());
    }
  }

  Future<void> _createBackup() async {
    final folder = _folder;
    if (folder == null) return;
    final l10n = AppLocalizations.of(context);
    final password = await showDialog<String>(
      context: context,
      builder: (_) =>
          _PasswordDialog(title: l10n.createBackupBtn, confirm: true),
    );
    if (password == null) return;

    await _run(() async {
      final dir = Directory(folder);
      await dir.create(recursive: true);
      final db = await ref.read(appDatabaseProvider.future);
      final created = await ref
          .read(backupServiceProvider)
          .runAutoBackupWithRotation(
            db: db,
            password: password,
            directory: dir,
          );
      await _load();
      _toast('${l10n.backupCreatedMsg}: ${p.basename(created.path)}');
    });
  }

  Future<void> _pickAndRestore() async {
    try {
      final picked = await FilePicker.pickFiles(type: FileType.any);
      final path = (picked?.isNotEmpty ?? false) ? picked!.first.path : null;
      if (path == null) return;
      if (!path.toLowerCase().endsWith('.sbak')) {
        _toast(_t(context, 'कृपया .sbak बैकअप फ़ाइल चुनें',
            'Please choose a .sbak backup file'));
        return;
      }
      await _restore(File(path));
    } catch (e) {
      _toast(e.toString());
    }
  }

  Future<void> _restore(File file) async {
    final l10n = AppLocalizations.of(context);
    final service = ref.read(backupServiceProvider);

    // 1. Structural check BEFORE asking for the password.
    try {
      await service.inspectBackupFile(file);
    } on BackupCorruptedException catch (e) {
      _toast('${l10n.backupCorruptedError}: ${e.message}');
      return;
    } catch (e) {
      _toast(e.toString());
      return;
    }
    if (!mounted) return;

    // 2. Confirm: restore can change existing data.
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded),
        title: Text(l10n.restoreBackupBtn),
        content: Text(_t(
            context,
            'रिस्टोर करने से आपका मौजूदा डेटा बदल सकता है। पहले नया बैकअप बना लेना बेहतर है। आगे बढ़ें?',
            'Restoring may change your current data. It is safer to create a fresh backup first. Continue?')),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.cancelBtn)),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.continueBtn)),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final password = await showDialog<String>(
      context: context,
      builder: (_) => _PasswordDialog(title: l10n.restoreBackupBtn),
    );
    if (password == null) return;

    await _run(() async {
      try {
        final db = await ref.read(appDatabaseProvider.future);
        final info = await service.restoreFromBackup(
          db: db,
          backupFile: file,
          password: password,
        );
        _toast('${l10n.backupRestoredMsg} (${info.recordCount})');
      } on BackupWrongPasswordException {
        _toast(l10n.backupWrongPasswordError);
      } on BackupCorruptedException catch (e) {
        _toast('${l10n.backupCorruptedError}: ${e.message}');
      } on BackupIncompatibleVersionException catch (e) {
        _toast(e.toString());
      }
    });
  }

  Future<void> _delete(_BackupItem it) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t(context, 'बैकअप हटाएँ?', 'Delete backup?')),
        content: Text(p.basename(it.file.path)),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.cancelBtn)),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(_t(context, 'हटाएँ', 'Delete'))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await it.file.delete();
      await _load();
    } catch (e) {
      _toast(e.toString());
    }
  }

  Future<void> _onAction(_Action a, _BackupItem it) async {
    switch (a) {
      case _Action.restore:
        await _restore(it.file);
      case _Action.share:
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(it.file.path)],
            subject: 'SaakhBahi Encrypted Backup (.sbak)',
          ),
        );
      case _Action.delete:
        await _delete(it);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final low = ref.watch(appPreferencesProvider).lowRamMode;
    final theme = Theme.of(context);
    final last = _items.isEmpty ? null : _items.first;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.backupScreenTitle)),
      body: GradientScaffoldBackground(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, 20 + MediaQuery.paddingOf(context).bottom),
          children: [
            if (_busy) const LinearProgressIndicator(),
            GlassCard(
              lowRamMode: low,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.sd_storage_outlined,
                      color: SaakhColors.giveOrange),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(l10n.offDeviceCopyReminder,
                        style: theme.textTheme.bodySmall),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassCard(
              lowRamMode: low,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.folder_outlined,
                        color: SaakhColors.accentTeal),
                    title: Text(l10n.backupFolderLabel),
                    subtitle: Text(_folder ?? '…',
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    trailing: TextButton(
                      onPressed: _busy ? null : _chooseFolder,
                      child: Text(l10n.changeBtn),
                    ),
                  ),
                  const Divider(),
                  DropdownButtonFormField<String>(
                    key: ValueKey(_schedule),
                    initialValue: _schedule,
                    decoration:
                        InputDecoration(labelText: l10n.autoBackupScheduleLabel),
                    items: [
                      DropdownMenuItem(
                          value: 'off', child: Text(l10n.autoBackupOff)),
                      DropdownMenuItem(
                          value: 'daily', child: Text(l10n.autoBackupDaily)),
                      DropdownMenuItem(
                          value: 'weekly', child: Text(l10n.autoBackupWeekly)),
                    ],
                    onChanged: _setSchedule,
                  ),
                  const SizedBox(height: 8),
                  Text(l10n.backupRetentionInfo,
                      style: theme.textTheme.bodySmall),
                  if (last != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      '${_t(context, 'आख़िरी बैकअप', 'Last backup')}: ${_dateFmt.format(last.modified)}',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _busy ? null : _createBackup,
                    icon: const Icon(Icons.enhanced_encryption_outlined),
                    label: Text(l10n.createBackupBtn),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _pickAndRestore,
                    icon: const Icon(Icons.restore_outlined),
                    label: Text(l10n.restoreBackupBtn),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.savedBackupsTitle,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            if (_items.isEmpty)
              GlassCard(
                lowRamMode: low,
                child: Text(l10n.noBackupsYet, textAlign: TextAlign.center),
              )
            else
              for (final it in _items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GlassCard(
                    lowRamMode: low,
                    padding: const EdgeInsets.all(12),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.lock_clock_outlined,
                          color: SaakhColors.accentTeal),
                      title: Text(p.basename(it.file.path),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                          '${_dateFmt.format(it.modified)} • ${_fmtSize(it.size)}'),
                      trailing: PopupMenuButton<_Action>(
                        enabled: !_busy,
                        onSelected: (a) => _onAction(a, it),
                        itemBuilder: (_) => [
                          PopupMenuItem(
                              value: _Action.restore,
                              child: Text(l10n.restoreBackupBtn)),
                          PopupMenuItem(
                              value: _Action.share,
                              child: Text(_t(context, 'शेयर करें', 'Share'))),
                          PopupMenuItem(
                              value: _Action.delete,
                              child: Text(_t(context, 'हटाएँ', 'Delete'))),
                        ],
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
