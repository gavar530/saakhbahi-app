import '../connect/connect_qr_screen.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/security/app_providers.dart';
import '../../services/app_share/app_share_service.dart';
import '../../services/app_share/desktop_companion_pairing_service.dart';
import '../../widgets/glass_card/glass_card.dart';

String _t(bool hi, String h, String e) => hi ? h : e;

class AppShareAndDevicesScreen extends ConsumerStatefulWidget {
  final String githubReleaseUrl;

  const AppShareAndDevicesScreen({
    super.key,
    this.githubReleaseUrl = 'https://github.com/your-username/saakhbahi/releases',
  });

  @override
  ConsumerState<AppShareAndDevicesScreen> createState() =>
      _AppShareAndDevicesScreenState();
}

class _AppShareAndDevicesScreenState
    extends ConsumerState<AppShareAndDevicesScreen> {
  static const _refreshEvery = Duration(seconds: 90);

  final _nameCtrl = TextEditingController(text: 'My Android SaakhBahi');
  CompanionDeviceKind _kind = CompanionDeviceKind.secondMobile;
  String? _pairingQrData;
  String? _pairingError;
  DateTime? _generatedAt;
  bool _loading = false;
  bool _showLinkQr = false;
  int _gen = 0; // drops stale async results
  Timer? _timer;

  bool get _isPlaceholderUrl => widget.githubReleaseUrl.contains('your-username');

  @override
  void initState() {
    super.initState();
    _initPairingQr();
    // Fresh QR regularly so an old screenshot can't be reused for pairing.
    _timer = Timer.periodic(_refreshEvery, (_) => _initPairingQr(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _initPairingQr({bool silent = false}) async {
    final gen = ++_gen;
    if (!silent) {
      setState(() {
        _loading = true;
        _pairingError = null;
      });
    }
    try {
      final service = DesktopCompanionPairingService(
        identityService: ref.read(peerIdentityServiceProvider),
      );
      final name = _nameCtrl.text.trim();
      final payload = await service.buildMyPairingQr(
        deviceName: name.isEmpty ? 'My Android SaakhBahi' : name,
        kind: _kind,
      );
      if (!mounted || gen != _gen) return;
      setState(() {
        _pairingQrData = payload.toQrString();
        _generatedAt = DateTime.now();
        _pairingError = null;
      });
    } catch (e) {
      if (mounted && gen == _gen) setState(() => _pairingError = e.toString());
    } finally {
      if (mounted && gen == _gen) setState(() => _loading = false);
    }
  }

  Future<void> _copy(String text, String msg) async {
    await Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.selectionClick();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Widget _qrBox(String data, {double size = 200}) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: QrImageView(data: data, size: size),
      );

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final isHi = prefs.locale.languageCode == 'hi';
    final text = Theme.of(context).textTheme;
    final url = widget.githubReleaseUrl;

    return Scaffold(
      appBar: AppBar(
        title: Text(_t(isHi, 'ऐप शेयर और मल्टी-डिवाइस', 'Share App & Linked Devices')),
      ),
      body: GradientScaffoldBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // ───────── Share app ─────────
              GlassCard(
                lowRamMode: prefs.lowRamMode,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(_t(isHi, 'SaakhBahi ऐप शेयर करें', 'Share SaakhBahi App'),
                        style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text(
                      _t(isHi,
                          'दोस्तों या परिवार के साथ SaakhBahi APK / GitHub लिंक शेयर करें।',
                          'Share the SaakhBahi download link with friends or family.'),
                      style: text.bodySmall,
                    ),
                    if (_isPlaceholderUrl) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded,
                              size: 18, color: Colors.orange),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _t(isHi, 'डाउनलोड लिंक अभी डमी है — असली GitHub URL डालें।',
                                  'Download link is still a placeholder — set your real GitHub URL.'),
                              style: text.bodySmall?.copyWith(color: Colors.orange),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () => AppShareService.shareApp(
                        appDownloadUrl: url,
                        isHindi: isHi,
                      ),
                      icon: const Icon(Icons.share_outlined),
                      label: Text(_t(isHi, 'ऐप लिंक शेयर करें', 'Share App Link')),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _copy(url, _t(isHi, 'लिंक कॉपी हुआ', 'Link copied')),
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            label: Text(_t(isHi, 'कॉपी', 'Copy')),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => setState(() => _showLinkQr = !_showLinkQr),
                            icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                            label: Text(_showLinkQr
                                ? _t(isHi, 'QR छुपाएँ', 'Hide QR')
                                : _t(isHi, 'QR दिखाएँ', 'Show QR')),
                          ),
                        ),
                      ],
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      child: _showLinkQr
                          ? Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Center(child: _qrBox(url, size: 180)),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // ───────── Pairing ─────────
              GlassCard(
                lowRamMode: prefs.lowRamMode,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _t(isHi, 'डेस्कटॉप या दूसरे मोबाइल से कनेक्ट करें',
                          'Pair Desktop or Second Mobile'),
                      textAlign: TextAlign.center,
                      style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _nameCtrl,
                      maxLength: 40,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _initPairingQr(),
                      decoration: InputDecoration(
                        labelText: _t(isHi, 'डिवाइस का नाम', 'Device name'),
                        counterText: '',
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.check_rounded),
                          onPressed: () => _initPairingQr(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final k in CompanionDeviceKind.values)
                          ChoiceChip(
                            label: Text(k.name),
                            selected: _kind == k,
                            onSelected: (_) {
                              setState(() => _kind = k);
                              _initPairingQr();
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Center(
                      child: SizedBox(
                        height: 224,
                        child: _loading
                            ? const Center(child: CircularProgressIndicator())
                            : _pairingError != null
                                ? Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.error_outline, size: 36),
                                      const SizedBox(height: 6),
                                      Text(
                                        _t(isHi, 'QR नहीं बन सका', 'Could not create QR'),
                                        style: text.bodyMedium,
                                      ),
                                      TextButton(
                                        onPressed: _initPairingQr,
                                        child: Text(_t(isHi, 'फिर कोशिश करें', 'Retry')),
                                      ),
                                    ],
                                  )
                                : _pairingQrData == null
                                    ? const SizedBox.shrink()
                                    : _qrBox(_pairingQrData!),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _t(
                        isHi,
                        'डेस्कटॉप या दूसरे फोन के SaakhBahi से यह QR स्कैन करें (एंड-टू-एंड एन्क्रिप्टेड कनेक्शन)।',
                        'Scan this QR from SaakhBahi on your Desktop or second mobile for E2EE pairing.',
                      ),
                      textAlign: TextAlign.center,
                      style: text.bodySmall,
                    ),
                    if (_generatedAt != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        _t(
                          isHi,
                          'बना: ${TimeOfDay.fromDateTime(_generatedAt!).format(context)} • हर 90 सेकंड में अपने-आप नया',
                          'Generated ${TimeOfDay.fromDateTime(_generatedAt!).format(context)} • auto-refreshes every 90s',
                        ),
                        textAlign: TextAlign.center,
                        style: text.labelSmall,
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _loading ? null : _initPairingQr,
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: Text(_t(isHi, 'नया QR', 'New QR')),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pairingQrData == null
                                ? null
                                : () => _copy(
                                      _pairingQrData!,
                                      _t(isHi, 'पेयरिंग कोड कॉपी हुआ — किसी को शेयर न करें',
                                          'Pairing code copied — do not share it publicly'),
                                    ),
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            label: Text(_t(isHi, 'कोड कॉपी', 'Copy code')),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
