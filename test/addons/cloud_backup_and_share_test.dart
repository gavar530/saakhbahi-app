import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:saakhbahi/services/app_share/desktop_companion_pairing_service.dart';
import 'package:saakhbahi/services/cloud_backup/self_server_backup_adapter.dart';

void main() {
  test('SelfServerBackupAdapter rejects insecure public HTTP URLs', () {
    expect(
      () => SelfServerBackupAdapter(
        baseUrl: Uri.parse('http://public-server.example.com/'),
      ),
      throwsArgumentError,
    );

    // HTTPS is accepted
    final ok = SelfServerBackupAdapter(
      baseUrl: Uri.parse('https://backup.example.com/'),
    );
    expect(ok.baseUrl.scheme, 'https');
  });

  test('CompanionPairingPayload encodes and decodes Desktop QR cleanly', () {
    final payload = CompanionPairingPayload(
      deviceName: 'My Windows Desktop',
      kind: CompanionDeviceKind.desktop,
      lanEndpoint: 'ws://192.168.1.10:8765',
      ed25519PublicKey: Uint8List.fromList(List.filled(32, 7)),
      x25519PublicKey: Uint8List.fromList(List.filled(32, 9)),
    );

    final parsed = CompanionPairingPayload.parseQrString(payload.toQrString());
    expect(parsed.deviceName, 'My Windows Desktop');
    expect(parsed.kind, CompanionDeviceKind.desktop);
    expect(parsed.lanEndpoint, 'ws://192.168.1.10:8765');
  });
}
