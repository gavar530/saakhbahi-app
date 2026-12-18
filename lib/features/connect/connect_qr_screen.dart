import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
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

class ConnectQrScreen extends ConsumerStatefulWidget {
  const ConnectQrScreen({super.key});

  @override
  ConsumerState<ConnectQrScreen> createState() => _ConnectQrScreenState();
}

class _ConnectQrScreenState extends ConsumerState<ConnectQrScreen> {
  DevicePublicIdentity? _myIdentity;
  bool _scanHandled = false;

  @override
  void initState() {
    super.initState();
    _loadMyIdentity();
  }

  Future<void> _loadMyIdentity() async {
    final db = await ref.read(appDatabaseProvider.future);
    final profile = await db.getUserProfile();
    final id = await ref
        .read(peerIdentityServiceProvider)
        .getMyPublicIdentity(profile?.fullName ?? 'SaakhBahi User');
    if (mounted) setState(() => _myIdentity = id);
  }

  Future<void> _handleScannedQr(String raw) async {
    if (_scanHandled || _myIdentity == null) return;
    _scanHandled = true;
    try {
      final peerIdCard = DevicePublicIdentity.parseQrPayload(raw);
      final code = await PeerIdentityService.computeMutualSecurityCode(
        myEdPub: _myIdentity!.ed25519PublicKey,
        peerEdPub: peerIdCard.ed25519PublicKey,
        myXPub: _myIdentity!.x25519PublicKey,
        peerXPub: peerIdCard.x25519PublicKey,
      );

      final db = await ref.read(appDatabaseProvider.future);
      await db.upsertPeer(
        displayName: peerIdCard.displayName,
        publicKeyEd25519: base64Encode(peerIdCard.ed25519PublicKey),
        publicKeyX25519: base64Encode(peerIdCard.x25519PublicKey),
        securityCodeFingerprint: code,
      );

      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.peerConnectedTitle),
          content: Text(
            '${peerIdCard.displayName}\n\n${l10n.securityCodeLabel}: $code\n\n${l10n.verifySecurityCodeHint}',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.continueBtn),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      _scanHandled = false;
    }
  }

  Future<void> _importSbahiFile() async {
    final l10n = AppLocalizations.of(context);
    final picked = await FilePicker.pickFiles(type: FileType.any);
    final path = (picked?.isNotEmpty ?? false) ? picked!.first.path : null;
    if (path == null) return;

    try {
      final bytes = await File(path).readAsBytes();
      final db = await ref.read(appDatabaseProvider.future);
      await ref
          .read(sbahiSyncServiceProvider)
          .importSbahiFile(db: db, sbahiBytes: bytes);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.sbahiImportedPendingMsg)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final dbAsync = ref.watch(appDatabaseProvider);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.connectQrTitle),
          bottom: TabBar(
            tabs: [
              Tab(icon: const Icon(Icons.qr_code_2), text: l10n.myQrTab),
              Tab(icon: const Icon(Icons.qr_code_scanner), text: l10n.scanQrTab),
              Tab(icon: const Icon(Icons.inbox_outlined), text: l10n.sbahiInboxTab),
            ],
          ),
        ),
        body: GradientScaffoldBackground(
          child: TabBarView(
            children: [
              // Tab 1: My Public Key QR
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: GlassCard(
                    lowRamMode: prefs.lowRamMode,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _myIdentity?.displayName ?? 'SaakhBahi',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 16),
                        if (_myIdentity != null)
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: QrImageView(
                              data: _myIdentity!.toQrPayload(),
                              size: 220,
                            ),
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
              ),

              // Tab 2: Live QR Scanner
              MobileScanner(
                controller: MobileScannerController(
                  detectionSpeed: DetectionSpeed.noDuplicates,
                ),
                onDetect: (capture) {
                  final raw = capture.barcodes.firstOrNull?.rawValue;
                  if (raw != null) _handleScannedQr(raw);
                },
              ),

              // Tab 3: Connected Peers & Pending .sbahi Accept/Reject Inbox
              dbAsync.when(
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
                        final peerById = {for (final p in peers) p.id: p};
                        return StreamBuilder<List<Message>>(
                          stream: db.watchPendingMessages(),
                          builder: (context, msgSnap) {
                            final pending = msgSnap.data ?? const <Message>[];
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (pending.isNotEmpty) ...[
                                  Text(
                                    l10n.pendingImportsTitle,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 8),
                                  ...pending.map((msg) {
                                    final peer = peerById[msg.peerId];
                                    final payload = SharedLoanEntryPayload.fromJson(
                                      jsonDecode(msg.payloadJson) as Map<String, dynamic>,
                                    );
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 10),
                                      child: GlassCard(
                                        lowRamMode: prefs.lowRamMode,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${peer?.displayName ?? payload.senderName} • ${Money(payload.principalPaise).formatInr()}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                              ),
                                            ),
                                            if (payload.reason != null)
                                              Text(payload.reason!),
                                            const SizedBox(height: 10),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: FilledButton(
                                                    onPressed: peer == null
                                                        ? null
                                                        : () => ref
                                                            .read(sbahiSyncServiceProvider)
                                                            .acceptIncomingEntry(
                                                              db: db,
                                                              message: msg,
                                                              peer: peer,
                                                            ),
                                                    child: Text(l10n.acceptBtn),
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: OutlinedButton(
                                                    onPressed: () => ref
                                                        .read(sbahiSyncServiceProvider)
                                                        .rejectIncomingEntry(
                                                          db: db,
                                                          messageId: msg.id,
                                                        ),
                                                    child: Text(l10n.rejectBtn),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }),
                                  const SizedBox(height: 14),
                                ],
                                Text(
                                  l10n.connectedPeersTitle,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 8),
                                if (peers.isEmpty)
                                  GlassCard(
                                    lowRamMode: prefs.lowRamMode,
                                    child: Text(
                                      l10n.noPeersConnected,
                                      textAlign: TextAlign.center,
                                    ),
                                  )
                                else
                                  ...peers.map((p) => Padding(
                                        padding: const EdgeInsets.only(bottom: 8),
                                        child: GlassCard(
                                          lowRamMode: prefs.lowRamMode,
                                          padding: const EdgeInsets.all(12),
                                          child: ListTile(
                                            contentPadding: EdgeInsets.zero,
                                            leading: Icon(
                                              p.verified
                                                  ? Icons.verified_user
                                                  : Icons.shield_outlined,
                                              color: p.verified
                                                  ? SaakhColors.receiveGreen
                                                  : SaakhColors.accentTeal,
                                            ),
                                            title: Text(p.displayName),
                                            subtitle: Text(
                                              '${l10n.securityCodeLabel}: ${p.securityCodeFingerprint}',
                                            ),
                                            trailing: TextButton(
                                              onPressed: () => db.setPeerVerified(
                                                p.id,
                                                !p.verified,
                                              ),
                                              child: Text(
                                                p.verified
                                                    ? l10n.verifiedBadge
                                                    : l10n.markVerifiedBtn,
                                              ),
                                            ),
                                          ),
                                        ),
                                      )),
                              ],
                            );
                          },
                        );
                      },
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
