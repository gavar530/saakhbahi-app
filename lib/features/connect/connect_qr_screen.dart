import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/database/app_database.dart';
import '../../core/money/money.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/sync/peer_identity_service.dart';
import '../../services/sync/sbahi_sync_service.dart';
import '../../widgets/glass_card/glass_card.dart';

final peerIdentityServiceProvider = Provider<PeerIdentityService>((ref) {
  return PeerIdentityService(keyManager: ref.watch(keyManagerProvider));
});

final sbahiSyncServiceProvider = Provider<SbahiSyncService>((ref) {
  return SbahiSyncService(
    identityService: ref.watch(peerIdentityServiceProvider),
    crypto: ref.watch(cryptoServiceProvider),
  );
});

String _t(BuildContext c, String hi, String en) =>
    Localizations.localeOf(c).languageCode == 'hi' ? hi : en;

class ConnectQrScreen extends ConsumerStatefulWidget {
  const ConnectQrScreen({super.key});

  @override
  ConsumerState<ConnectQrScreen> createState() => _ConnectQrScreenState();
}

class _ConnectQrScreenState extends ConsumerState<ConnectQrScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final TabController _tabs = TabController(length: 3, vsync: this);

  // One controller for the screen's life (was re-created on every rebuild).
  final MobileScannerController _scanner = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    autoStart: false,
  );

  DevicePublicIdentity? _myIdentity;
  bool _scanBusy = false;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabs.addListener(_onTab);
    _loadMyIdentity();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabs.removeListener(_onTab);
    _tabs.dispose();
    unawaited(_scanner.dispose());
    super.dispose();
  }

  // Camera runs only on the Scan tab and while the app is in the foreground.
  void _onTab() {
    if (!_tabs.indexIsChanging) _setScanning(_tabs.index == 1);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _setScanning(state == AppLifecycleState.resumed && _tabs.index == 1);
  }

  Future<void> _setScanning(bool on) async {
    try {
      if (on) {
        await _scanner.start();
      } else {
        await _scanner.stop();
      }
    } catch (_) {
      // Already started/stopped, or camera permission denied.
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _guard(Future<void> Function() job, {String? okMsg}) async {
    try {
      await job();
      if (okMsg != null) _toast(okMsg);
    } catch (e) {
      _toast(e.toString());
    }
  }

  Future<void> _loadMyIdentity() async {
    try {
      final db = await ref.read(appDatabaseProvider.future);
      final profile = await db.getUserProfile();
      final id = await ref
          .read(peerIdentityServiceProvider)
          .getMyPublicIdentity(profile?.fullName ?? 'SaakhBahi User');
      if (mounted) setState(() => _myIdentity = id);
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  DevicePublicIdentity? _tryParse(String raw) {
    try {
      return DevicePublicIdentity.parseQrPayload(raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> _handleScannedQr(String raw) async {
    final me = _myIdentity;
    if (_scanBusy || me == null) return;
    _scanBusy = true;
    try {
      final peerCard = _tryParse(raw);
      if (peerCard == null) {
        _toast(_t(context, 'यह SaakhBahi का सही QR नहीं है',
            'This is not a valid SaakhBahi QR'));
        return;
      }
      if (base64Encode(peerCard.ed25519PublicKey) ==
          base64Encode(me.ed25519PublicKey)) {
        _toast(_t(context, 'यह आपका अपना QR है', 'This is your own QR'));
        return;
      }

      final code = await PeerIdentityService.computeMutualSecurityCode(
        myEdPub: me.ed25519PublicKey,
        peerEdPub: peerCard.ed25519PublicKey,
        myXPub: me.x25519PublicKey,
        peerXPub: peerCard.x25519PublicKey,
      );

      final db = await ref.read(appDatabaseProvider.future);
      await db.upsertPeer(
        displayName: peerCard.displayName,
        publicKeyEd25519: base64Encode(peerCard.ed25519PublicKey),
        publicKeyX25519: base64Encode(peerCard.x25519PublicKey),
        securityCodeFingerprint: code,
      );
      unawaited(HapticFeedback.mediumImpact());

      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.verified_user_outlined),
          title: Text(l10n.peerConnectedTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(peerCard.displayName,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Text(l10n.securityCodeLabel),
              SelectableText(
                code,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 20,
                  letterSpacing: 2,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(l10n.verifySecurityCodeHint),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Clipboard.setData(ClipboardData(text: code)),
              child: Text(_t(ctx, 'कोड कॉपी करें', 'Copy code')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.continueBtn),
            ),
          ],
        ),
      );
      if (mounted) _tabs.animateTo(2);
    } catch (e) {
      _toast(e.toString());
    } finally {
      // Short cooldown so the same QR is not processed again at once.
      await Future<void>.delayed(const Duration(seconds: 2));
      _scanBusy = false;
    }
  }

  Future<void> _importSbahiFile() async {
    final l10n = AppLocalizations.of(context);
    try {
      final picked = await FilePicker.pickFiles(type: FileType.any);
      final path = (picked?.isNotEmpty ?? false) ? picked!.first.path : null;
      if (path == null) return;
      if (!path.toLowerCase().endsWith('.sbahi')) {
        _toast(_t(context, 'कृपया .sbahi फ़ाइल चुनें',
            'Please choose a .sbahi file'));
        return;
      }
      final bytes = await File(path).readAsBytes();
      final db = await ref.read(appDatabaseProvider.future);
      await ref
          .read(sbahiSyncServiceProvider)
          .importSbahiFile(db: db, sbahiBytes: bytes);
      _toast(l10n.sbahiImportedPendingMsg);
    } catch (e) {
      _toast(e.toString());
    }
  }

  SharedLoanEntryPayload? _parsePayload(Message m) {
    try {
      return SharedLoanEntryPayload.fromJson(
        jsonDecode(m.payloadJson) as Map<String, dynamic>,
      );
    } catch (_) {
      return null; // A bad message must not crash the whole inbox.
    }
  }

  Future<void> _reject(AppDatabase db, Message msg) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.rejectBtn),
        content: Text(_t(ctx, 'यह एंट्री हटा दी जाएगी। पक्का?',
            'This entry will be discarded. Are you sure?')),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.cancelBtn)),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.rejectBtn)),
        ],
      ),
    );
    if (ok != true) return;
    await _guard(() => ref
        .read(sbahiSyncServiceProvider)
        .rejectIncomingEntry(db: db, messageId: msg.id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final low = ref.watch(appPreferencesProvider).lowRamMode;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.connectQrTitle),
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            Tab(icon: const Icon(Icons.qr_code_2), text: l10n.myQrTab),
            Tab(icon: const Icon(Icons.qr_code_scanner), text: l10n.scanQrTab),
            Tab(icon: const Icon(Icons.inbox_outlined), text: l10n.sbahiInboxTab),
          ],
        ),
      ),
      body: GradientScaffoldBackground(
        child: TabBarView(
          controller: _tabs,
          children: [
            _myQrTab(l10n, low),
            _scanTab(),
            _inboxTab(l10n, low),
          ],
        ),
      ),
    );
  }

  // ───────────── Tab 1: my QR ─────────────
  Widget _myQrTab(AppLocalizations l10n, bool low) {
    final id = _myIdentity;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: GlassCard(
          lowRamMode: low,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                id?.displayName ?? 'SaakhBahi',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              if (id != null)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: QrImageView(data: id.toQrPayload(), size: 220),
                )
              else if (_loadFailed)
                TextButton.icon(
                  onPressed: () {
                    setState(() => _loadFailed = false);
                    _loadMyIdentity();
                  },
                  icon: const Icon(Icons.refresh),
                  label: Text(_t(context, 'फिर कोशिश करें', 'Try again')),
                )
              else
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(),
                ),
              const SizedBox(height: 14),
              Text(
                l10n.myQrSubtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────── Tab 2: scanner ─────────────
  Widget _scanTab() {
    return Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          controller: _scanner,
          onDetect: (capture) {
            final raw = capture.barcodes.firstOrNull?.rawValue;
            if (raw != null) _handleScannedQr(raw);
          },
        ),
        IgnorePointer(
          child: Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white70, width: 2.5),
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
        ),
        Positioned(
          right: 20,
          bottom: 24,
          child: IconButton.filledTonal(
            tooltip: _t(context, 'टॉर्च', 'Torch'),
            onPressed: () => _guard(_scanner.toggleTorch),
            icon: const Icon(Icons.flashlight_on_outlined),
          ),
        ),
      ],
    );
  }

  // ───────────── Tab 3: peers + pending inbox ─────────────
  Widget _inboxTab(AppLocalizations l10n, bool low) {
    final dbAsync = ref.watch(appDatabaseProvider);
    return dbAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text(e.toString())),
      data: (db) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ElevatedButton.icon(
            onPressed: _importSbahiFile,
            icon: const Icon(Icons.file_open_outlined),
            label: Text(l10n.importSbahiBtn),
          ),
          const SizedBox(height: 16),
          StreamBuilder<List<Peer>>(
            stream: db.watchPeers(),
            builder: (context, peerSnap) {
              final peers = peerSnap.data ?? const <Peer>[];
              final peerById = {for (final peer in peers) peer.id: peer};
              return StreamBuilder<List<Message>>(
                stream: db.watchPendingMessages(),
                builder: (context, msgSnap) {
                  final pending = msgSnap.data ?? const <Message>[];
                  final titleStyle = Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (pending.isNotEmpty) ...[
                        Text(l10n.pendingImportsTitle, style: titleStyle),
                        const SizedBox(height: 8),
                        for (final msg in pending)
                          _pendingCard(db, msg, peerById[msg.peerId], l10n, low),
                        const SizedBox(height: 14),
                      ],
                      Text(l10n.connectedPeersTitle, style: titleStyle),
                      const SizedBox(height: 8),
                      if (peers.isEmpty)
                        GlassCard(
                          lowRamMode: low,
                          child: Text(l10n.noPeersConnected,
                              textAlign: TextAlign.center),
                        )
                      else
                        for (final peer in peers) _peerCard(db, peer, l10n, low),
                    ],
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _pendingCard(
    AppDatabase db,
    Message msg,
    Peer? peer,
    AppLocalizations l10n,
    bool low,
  ) {
    final payload = _parsePayload(msg);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        lowRamMode: low,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              payload == null
                  ? _t(context, 'ख़राब या अधूरी एंट्री', 'Invalid entry')
                  : '${peer?.displayName ?? payload.senderName} • ${Money(payload.principalPaise).formatInr()}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            if (payload != null && payload.reason != null)
              Text(payload.reason!),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: (peer == null || payload == null)
                        ? null
                        : () => _guard(() async {
                              await ref
                                  .read(sbahiSyncServiceProvider)
                                  .acceptIncomingEntry(
                                    db: db,
                                    message: msg,
                                    peer: peer,
                                  );
                            }),
                    child: Text(l10n.acceptBtn),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _reject(db, msg),
                    child: Text(l10n.rejectBtn),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _peerCard(AppDatabase db, Peer peer, AppLocalizations l10n, bool low) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        lowRamMode: low,
        padding: const EdgeInsets.all(12),
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            peer.verified ? Icons.verified_user : Icons.shield_outlined,
            color: peer.verified
                ? SaakhColors.receiveGreen
                : SaakhColors.accentTeal,
          ),
          title: Text(peer.displayName),
          subtitle: Text(
            '${l10n.securityCodeLabel}: ${peer.securityCodeFingerprint}',
          ),
          trailing: TextButton(
            onPressed: () =>
                _guard(() => db.setPeerVerified(peer.id, !peer.verified)),
            child: Text(
              peer.verified ? l10n.verifiedBadge : l10n.markVerifiedBtn,
            ),
          ),
        ),
      ),
    );
  }
}
