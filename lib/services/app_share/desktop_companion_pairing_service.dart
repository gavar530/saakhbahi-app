import 'dart:convert';
import 'dart:typed_data';

import '../sync/peer_identity_service.dart';

enum CompanionDeviceKind { desktop, secondMobile }

class CompanionPairingPayload {
  final String deviceName;
  final CompanionDeviceKind kind;
  final String? lanEndpoint; // e.g., ws://192.168.1.25:8765
  final Uint8List ed25519PublicKey;
  final Uint8List x25519PublicKey;

  const CompanionPairingPayload({
    required this.deviceName,
    required this.kind,
    this.lanEndpoint,
    required this.ed25519PublicKey,
    required this.x25519PublicKey,
  });

  String toQrString() {
    final map = {
      'v': 1,
      'type': 'companion',
      'name': deviceName,
      'kind': kind.name,
      'lan': lanEndpoint,
      'ed': base64UrlEncode(ed25519PublicKey),
      'x': base64UrlEncode(x25519PublicKey),
    };
    return 'saakhbahi://companion?d=${base64UrlEncode(utf8.encode(jsonEncode(map)))}';
  }

  static CompanionPairingPayload parseQrString(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.scheme != 'saakhbahi' || uri.host != 'companion') {
      throw const FormatException('Not a valid SaakhBahi companion pairing QR.');
    }
    final data = uri.queryParameters['d'];
    if (data == null || data.isEmpty) {
      throw const FormatException('Missing companion QR payload.');
    }
    final map =
        jsonDecode(utf8.decode(base64Url.decode(data))) as Map<String, dynamic>;
    return CompanionPairingPayload(
      deviceName: (map['name'] as String?) ?? 'Companion Device',
      kind: map['kind'] == 'desktop'
          ? CompanionDeviceKind.desktop
          : CompanionDeviceKind.secondMobile,
      lanEndpoint: map['lan'] as String?,
      ed25519PublicKey: Uint8List.fromList(base64Url.decode(map['ed'] as String)),
      x25519PublicKey: Uint8List.fromList(base64Url.decode(map['x'] as String)),
    );
  }
}

class DesktopCompanionPairingService {
  final PeerIdentityService _identityService;

  DesktopCompanionPairingService({required PeerIdentityService identityService})
      : _identityService = identityService;

  Future<CompanionPairingPayload> buildMyPairingQr({
    required String deviceName,
    required CompanionDeviceKind kind,
    String? lanEndpoint,
  }) async {
    final pub = await _identityService.getMyPublicIdentity(deviceName);
    return CompanionPairingPayload(
      deviceName: pub.displayName,
      kind: kind,
      lanEndpoint: lanEndpoint,
      ed25519PublicKey: pub.ed25519PublicKey,
      x25519PublicKey: pub.x25519PublicKey,
    );
  }
}
