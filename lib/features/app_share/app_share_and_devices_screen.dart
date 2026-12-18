import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/security/app_providers.dart';
import '../../services/app_share/app_share_service.dart';
import '../../services/app_share/desktop_companion_pairing_service.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../connect/connect_qr_screen.dart';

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
  String? _pairingQrData;

  @override
  void initState() {
    super.initState();
    _initPairingQr();
  }

  Future<void> _initPairingQr() async {
    final service = DesktopCompanionPairingService(
      identityService: ref.read(peerIdentityServiceProvider),
    );
    final payload = await service.buildMyPairingQr(
      deviceName: 'My Android SaakhBahi',
      kind: CompanionDeviceKind.secondMobile,
    );
    if (mounted) setState(() => _pairingQrData = payload.toQrString());
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final isHi = prefs.locale.languageCode == 'hi';

    return Scaffold(
      appBar: AppBar(
        title: Text(isHi ? 'ऐप शेयर और मल्टी-डिवाइस' : 'Share App & Linked Devices'),
      ),
      body: GradientScaffoldBackground(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isHi ? 'साखबही ऐप शेयर करें' : 'Share SaakhBahi App',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isHi
                        ? 'दोस्तों या परिवार के साथ साखबही APK / GitHub लिंक शेयर करें।'
                        : 'Share the SaakhBahi download link with friends or family.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () => AppShareService.shareApp(
                      appDownloadUrl: widget.githubReleaseUrl,
                      isHindi: isHi,
                    ),
                    icon: const Icon(Icons.share_outlined),
                    label: Text(isHi ? 'ऐप लिंक शेयर करें' : 'Share App Link'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Column(
                children: [
                  Text(
                    isHi
                        ? 'डेस्कटॉप या दूसरे मोबाइल से कनेक्ट करें'
                        : 'Pair Desktop or Second Mobile',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  if (_pairingQrData != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: QrImageView(data: _pairingQrData!, size: 200),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    isHi
                        ? 'डेस्कटॉप या दूसरे फोन के साखबही से यह QR स्कैन करें (एंड-टू-एंड एन्क्रिप्टेड कनेक्शन)।'
                        : 'Scan this QR from SaakhBahi on your Desktop or second mobile for E2EE pairing.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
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
