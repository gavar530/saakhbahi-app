import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

String _t(bool hi, String h, String e) => hi ? h : e;

class _Result {
  final String msg;
  final String? copy;
  const _Result(this.msg, [this.copy]);
}

/// Unified Cloud, Email, Self-Server encrypted backup hub.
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
  final Map<String, DateTime> _last = {};
  bool _allowLanHttp = false;
  bool _busy = false;
  String? _phase;

  bool get _hi => ref.read(appPreferencesProvider).locale.languageCode == 'hi';

  @override
  void dispose() {
    _serverUrlCtrl.dispose();
    _serverTokenCtrl.dispose();
    _driveTokenCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  // ───────────────────────── helpers ─────────────────────────

  void _toast(String msg, {String? copy}) {
    if (!mounted) return;
    final m = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    m.showSnackBar(
      SnackBar(
        content: Text(msg),
        action: copy == null
            ? null
            : SnackBarAction(
                label: _t(_hi, 'कॉपी', 'Copy'),
                onPressed: () => Clipboard.setData(ClipboardData(text: copy)),
              ),
      ),
    );
  }

  Future<void> _paste(TextEditingController c) async {
    final d = await Clipboard.getData(Clipboard.kTextPlain);
    if (d?.text != null) setState(() => c.text = d!.text!.trim());
  }

  /// Removes leftover plaintext-free temp backups from earlier runs.
  Future<void> _cleanOldTemp(Directory tmp) async {
    try {
      await for (final e in tmp.list()) {
        final name = p.basename(e.path);
        if (e is File &&
            name.startsWith('saakhbahi_cloud_') &&
            name.endsWith('.sbak')) {
          await e.delete();
        }
      }
    } catch (_) {}
  }

  Future<File?> _createTempEncryptedSbak() async {
    final pass = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _PasswordDialog(isHi: _hi),
    );
    if (pass == null || pass.length < 8) return null;

    final db = await ref.read(appDatabaseProvider.future);
    final tmp = await getTemporaryDirectory();
    await _cleanOldTemp(tmp);
    final outFile = File(
      p.join(tmp.path,
          'saakhbahi_cloud_${DateTime.now().millisecondsSinceEpoch}.sbak'),
    );
    final service =
        EncryptedBackupService(crypto: ref.read(cryptoServiceProvider));
    return service.createEncryptedBackup(
      db: db,
      password: pass,
      outputFile: outFile,
    );
  }

  /// Single pipeline: password → encrypt → upload → cleanup → toast.
  Future<void> _run(
    String key,
    Future<_Result> Function(File f) upload, {
    bool deleteAfter = true,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _phase = _t(_hi, 'एन्क्रिप्ट हो रहा है…', 'Encrypting…');
    });
    File? file;
    try {
      file = await _createTempEncryptedSbak();
      if (file == null) return;
      if (mounted) {
        setState(() => _phase = _t(_hi, 'भेजा जा रहा है…', 'Sending…'));
      }
      final r = await upload(file);
      _last[key] = DateTime.now();
      HapticFeedback.mediumImpact();
      _toast(r.msg, copy: r.copy);
    } catch (e) {
      _toast(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (deleteAfter && file != null) {
        try {
          await file.delete();
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          _busy = false;
          _phase = null;
        });
      }
    }
  }

  // ───────────────────────── actions ─────────────────────────

  Future<void> _backupToEmail() async {
    final mail = _emailCtrl.text.trim();
    if (mail.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(mail)) {
      _toast(_t(_hi, 'ईमेल सही नहीं है', 'Invalid email address'));
      return;
    }
    // Share sheet reads the file asynchronously → keep it, cleaned on next run.
    await _run('email', (f) async {
      await EmailBackupAdapter.shareEncryptedBackupToEmail(
        encryptedSbakFile: f,
        userEmail: mail,
      );
      return _Result(_t(_hi, 'शेयर शीट खुल गई', 'Share sheet opened'));
    }, deleteAfter: false);
  }

  Future<void> _backupToGoogleDrive() async {
    final token = _driveTokenCtrl.text.trim();
    if (token.isEmpty) {
      _toast(_t(_hi, 'Google Access Token डालें', 'Enter Google access token'));
      return;
    }
    await _run('drive', (f) async {
      final adapter = GoogleDriveBackupAdapter(accessTokenProvider: () async => token);
      final id = await adapter.uploadEncryptedBackup(f);
      return _Result(
        _t(_hi, 'Google Drive पर अपलोड हुआ ($id)', 'Uploaded to Google Drive ($id)'),
        '$id',
      );
    });
  }

  Future<void> _backupToSelfServer() async {
    final u = Uri.tryParse(_serverUrlCtrl.text.trim());
    final token = _serverTokenCtrl.text.trim();
    final okScheme =
        u != null && (u.scheme == 'https' || (u.scheme == 'http' && _allowLanHttp));
    if (u == null || u.host.isEmpty || !okScheme) {
      _toast(_t(
        _hi,
        'सही HTTPS URL डालें (HTTP सिर्फ LAN स्विच ON होने पर)',
        'Enter a valid HTTPS URL (HTTP only with LAN switch ON)',
      ));
      return;
    }
    if (token.isEmpty) {
      _toast(_t(_hi, 'Bearer टोकन डालें', 'Enter bearer token'));
      return;
    }
    await _run('server', (f) async {
      final adapter = SelfServerBackupAdapter(
        baseUrl: u,
        bearerToken: token,
        allowLocalLanHttp: _allowLanHttp,
      );
      final id = await adapter.uploadEncryptedBackup(f);
      return _Result(
        _t(_hi, 'सेल्फ सर्वर पर अपलोड हुआ: $id', 'Uploaded to Self-Server: $id'),
        '$id',
      );
    });
  }

  // ───────────────────────── UI ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final hi = prefs.locale.languageCode == 'hi';
    final low = prefs.lowRamMode;
    final btn = _busy;

    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_t(hi, 'क्लाउड व सेल्फ-सर्वर बैकअप', 'Cloud & Self-Server Backup')),
          bottom: _busy
              ? const PreferredSize(
                  preferredSize: Size.fromHeight(3),
                  child: LinearProgressIndicator(minHeight: 3),
                )
              : null,
        ),
        body: GradientScaffoldBackground(
          child: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                GlassCard(
                  lowRamMode: low,
                  child: Row(
                    children: [
                      const Icon(Icons.enhanced_encryption,
                          color: SaakhColors.accentTeal),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _t(
                            hi,
                            'सभी बैकअप पहले आपके फोन पर Argon2id + AES-256-GCM से एन्क्रिप्ट होते हैं। केवल जुड़े हुए खाताधारक ही बैकअप में जाते हैं—अन्य फोन कॉन्टैक्ट कभी नहीं।',
                            'All backups are encrypted on-device with Argon2id + AES-256-GCM before upload. Unlinked phone contacts are strictly excluded.',
                          ),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_phase != null) ...[
                  const SizedBox(height: 10),
                  Center(
                    child: Text(_phase!,
                        style: Theme.of(context).textTheme.labelMedium),
                  ),
                ],
                const SizedBox(height: 14),
                _Section(
                  lowRam: low,
                  hi: hi,
                  icon: Icons.email_outlined,
                  title: _t(hi, '1. Gmail / Email बैकअप', '1. Gmail / Email Encrypted Copy'),
                  last: _last['email'],
                  children: [
                    TextField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: InputDecoration(
                        labelText: _t(hi, 'आपका ईमेल (वैकल्पिक)', 'Your Email (Optional)'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: btn ? null : _backupToEmail,
                      icon: const Icon(Icons.send_outlined),
                      label: Text(_t(hi, 'Gmail/Email पर .sbak भेजें', 'Send .sbak via Gmail/Email')),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _Section(
                  lowRam: low,
                  hi: hi,
                  icon: Icons.cloud_upload_outlined,
                  title: _t(hi, '2. Google Drive (appDataFolder)', '2. Google Drive Backup'),
                  last: _last['drive'],
                  children: [
                    TextField(
                      controller: _driveTokenCtrl,
                      obscureText: true,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: 'Google OAuth Access Token',
                        helperText: _t(hi, 'टोकन लगभग 1 घंटे में एक्सपायर होता है',
                            'Tokens expire in about 1 hour'),
                        suffixIcon: IconButton(
                          tooltip: _t(hi, 'पेस्ट', 'Paste'),
                          icon: const Icon(Icons.content_paste_rounded),
                          onPressed: () => _paste(_driveTokenCtrl),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: btn ? null : _backupToGoogleDrive,
                      icon: const Icon(Icons.cloud_upload_outlined),
                      label: Text(_t(hi, 'Google Drive पर अपलोड करें', 'Upload to Google Drive')),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _Section(
                  lowRam: low,
                  hi: hi,
                  icon: Icons.dns_outlined,
                  title: _t(hi, '3. सेल्फ-होस्टेड सर्वर (HTTPS)', '3. Self-Hosted Server Backup'),
                  last: _last['server'],
                  children: [
                    TextField(
                      controller: _serverUrlCtrl,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'https://backup.yourdomain.com/',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _serverTokenCtrl,
                      obscureText: true,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: _t(hi, 'API / Bearer टोकन', 'Bearer Token'),
                        suffixIcon: IconButton(
                          tooltip: _t(hi, 'पेस्ट', 'Paste'),
                          icon: const Icon(Icons.content_paste_rounded),
                          onPressed: () => _paste(_serverTokenCtrl),
                        ),
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        _t(hi, 'लोकल Wi-Fi LAN पर HTTP की अनुमति दें',
                            'Allow HTTP on local Wi-Fi LAN only'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      value: _allowLanHttp,
                      onChanged: (v) => setState(() => _allowLanHttp = v),
                    ),
                    ElevatedButton.icon(
                      onPressed: btn ? null : _backupToSelfServer,
                      icon: const Icon(Icons.dns_outlined),
                      label: Text(_t(hi, 'सेल्फ सर्वर पर अपलोड करें', 'Upload to Self-Server')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable card: title row + "last backup" chip + children.
class _Section extends StatelessWidget {
  final bool lowRam;
  final bool hi;
  final IconData icon;
  final String title;
  final DateTime? last;
  final List<Widget> children;

  const _Section({
    required this.lowRam,
    required this.hi,
    required this.icon,
    required this.title,
    required this.last,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      lowRamMode: lowRam,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: SaakhColors.accentTeal),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
              if (last != null)
                Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.check_circle, size: 16),
                  label: Text(TimeOfDay.fromDateTime(last!).format(context)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

/// Own StatefulWidget so controllers are disposed safely (no use-after-dispose).
class _PasswordDialog extends StatefulWidget {
  final bool isHi;
  const _PasswordDialog({required this.isHi});

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _pass = TextEditingController();
  final _confirm = TextEditingController();
  bool _show = false;

  @override
  void dispose() {
    _pass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  int get _score {
    final s = _pass.text;
    var n = 0;
    if (s.length >= 8) n++;
    if (s.length >= 12) n++;
    if (RegExp(r'[a-z]').hasMatch(s) &&
        RegExp(r'[A-Z]').hasMatch(s) &&
        RegExp(r'\d').hasMatch(s)) {
      n++;
    }
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(s)) n++;
    return n;
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.isHi;
    final valid = _pass.text.length >= 8 && _pass.text == _confirm.text;
    final labels = [
      _t(hi, 'कमज़ोर', 'Weak'),
      _t(hi, 'कमज़ोर', 'Weak'),
      _t(hi, 'ठीक-ठाक', 'Fair'),
      _t(hi, 'अच्छा', 'Good'),
      _t(hi, 'मज़बूत', 'Strong'),
    ];
    final colors = [Colors.red, Colors.red, Colors.orange, Colors.lightGreen, Colors.green];

    return AlertDialog(
      title: Text(_t(hi, 'बैकअप पासवर्ड', 'Backup Password')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _pass,
              obscureText: !_show,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: _t(hi, 'पासवर्ड (कम से कम 8 अक्षर)', 'Password (min 8 chars)'),
                suffixIcon: IconButton(
                  icon: Icon(_show ? Icons.visibility_off : Icons.visibility),
                  onPressed: () => setState(() => _show = !_show),
                ),
              ),
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: _pass.text.isEmpty ? 0 : (_score + 1) / 5,
              color: colors[_score],
              minHeight: 4,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Text(_pass.text.isEmpty ? '' : labels[_score],
                  style: Theme.of(context).textTheme.labelSmall),
            ),
            TextField(
              controller: _confirm,
              obscureText: !_show,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: _t(hi, 'पासवर्ड दोबारा डालें', 'Confirm password'),
                errorText: _confirm.text.isNotEmpty && _confirm.text != _pass.text
                    ? _t(hi, 'पासवर्ड मेल नहीं खाते', 'Passwords do not match')
                    : null,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _t(hi, '⚠️ पासवर्ड भूलने पर बैकअप रिस्टोर नहीं हो सकेगा।',
                  '⚠️ If you forget this password, the backup cannot be restored.'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(_t(hi, 'रद्द करें', 'Cancel')),
        ),
        FilledButton(
          onPressed: valid ? () => Navigator.of(context).pop(_pass.text) : null,
          child: Text(_t(hi, 'आगे बढ़ें', 'Continue')),
        ),
      ],
    );
  }
}
