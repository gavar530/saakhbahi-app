import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../core/security/crypto_service.dart';
import '../../core/security/key_manager.dart';

class DevicePublicIdentity {
  final String displayName;
  final Uint8List ed25519PublicKey;
  final Uint8List x25519PublicKey;

  const DevicePublicIdentity({
    required this.displayName,
    required this.ed25519PublicKey,
    required this.x25519PublicKey,
  });

  String toQrPayload() {
    final map = {
      'v': 1,
      'app': 'saakhbahi',
      'name': displayName,
      'ed': base64UrlEncode(ed25519PublicKey),
      'x': base64UrlEncode(x25519PublicKey),
    };
    return 'saakhbahi://peer?d=${base64UrlEncode(utf8.encode(jsonEncode(map)))}';
  }

  static DevicePublicIdentity parseQrPayload(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.scheme != 'saakhbahi' || uri.host != 'peer') {
      throw const FormatException('Not a valid SaakhBahi peer QR code.');
    }
    final dataB64 = uri.queryParameters['d'];
    if (dataB64 == null || dataB64.isEmpty) {
      throw const FormatException('Missing peer QR payload.');
    }
    final decoded =
        jsonDecode(utf8.decode(base64Url.decode(dataB64))) as Map<String, dynamic>;
    if (decoded['app'] != 'saakhbahi' || decoded['v'] != 1) {
      throw const FormatException('Unsupported SaakhBahi QR version.');
    }
    final ed = Uint8List.fromList(base64Url.decode(decoded['ed'] as String));
    final x = Uint8List.fromList(base64Url.decode(decoded['x'] as String));
    if (ed.length != 32 || x.length != 32) {
      throw const FormatException('Invalid public key length in QR code.');
    }
    return DevicePublicIdentity(
      displayName: (decoded['name'] as String?)?.trim().isNotEmpty == true
          ? (decoded['name'] as String).trim()
          : 'SaakhBahi Peer',
      ed25519PublicKey: ed,
      x25519PublicKey: x,
    );
  }
}

class DeviceKeyBundle {
  final SimpleKeyPairData ed25519KeyPair;
  final SimpleKeyPairData x25519KeyPair;

  const DeviceKeyBundle({
    required this.ed25519KeyPair,
    required this.x25519KeyPair,
  });
}

/// Manages this device's Ed25519 (signing) and X25519 (key agreement) keypairs
/// inside Android Keystore and computes mutual human-verifiable Security Codes.
class PeerIdentityService {
  final KeyManager _keyManager;
  final Ed25519 _ed25519 = Ed25519();
  final X25519 _x25519 = X25519();

  PeerIdentityService({required KeyManager keyManager})
      : _keyManager = keyManager;

  Future<DeviceKeyBundle> getOrCreateDeviceKeys() async {
    final existing = await _keyManager.getSyncIdentityKeysJson();
    if (existing != null) {
      final map = jsonDecode(existing) as Map<String, dynamic>;
      final edSeed = base64Decode(map['edSeed'] as String);
      final xSeed = base64Decode(map['xSeed'] as String);
      final edPair = await _ed25519.newKeyPairFromSeed(edSeed);
      final xPair = await _x25519.newKeyPairFromSeed(xSeed);
      return DeviceKeyBundle(
        ed25519KeyPair: await edPair.extract(),
        x25519KeyPair: await xPair.extract(),
      );
    }

    final edPair = await _ed25519.newKeyPair();
    final xPair = await _x25519.newKeyPair();
    final edData = await edPair.extract();
    final xData = await xPair.extract();

    await _keyManager.setSyncIdentityKeysJson(
      jsonEncode({
        'edSeed': base64Encode(edData.bytes),
        'xSeed': base64Encode(xData.bytes),
      }),
    );

    return DeviceKeyBundle(ed25519KeyPair: edData, x25519KeyPair: xData);
  }

  Future<DevicePublicIdentity> getMyPublicIdentity(String displayName) async {
    final bundle = await getOrCreateDeviceKeys();
    return DevicePublicIdentity(
      displayName: displayName.trim().isEmpty ? 'SaakhBahi User' : displayName.trim(),
      ed25519PublicKey: Uint8List.fromList(bundle.ed25519KeyPair.publicKey.bytes),
      x25519PublicKey: Uint8List.fromList(bundle.x25519KeyPair.publicKey.bytes),
    );
  }

  /// Computes a symmetric 12-digit Security Code (`XXXX-XXXX-XXXX`) that is
  /// identical on both devices so peers can verify there is no MITM attack.
  static Future<String> computeMutualSecurityCode({
    required Uint8List myEdPub,
    required Uint8List peerEdPub,
    required Uint8List myXPub,
    required Uint8List peerXPub,
  }) async {
    final edList = [CryptoService.bytesToHex(myEdPub), CryptoService.bytesToHex(peerEdPub)]
      ..sort();
    final xList = [CryptoService.bytesToHex(myXPub), CryptoService.bytesToHex(peerXPub)]
      ..sort();

    final material = utf8.encode('saakhbahi:sec:v1:${edList[0]}:${edList[1]}:${xList[0]}:${xList[1]}');
    final digest = await Sha256().hash(material);
    final b = digest.bytes;

    // Derive 3 groups of 4 decimal digits (0000-9999)
    final g1 = ((b[0] << 8) | b[1]) % 10000;
    final g2 = ((b[2] << 8) | b[3]) % 10000;
    final g3 = ((b[4] << 8) | b[5]) % 10000;
    return '${g1.toString().padLeft(4, '0')}-${g2.toString().padLeft(4, '0')}-${g3.toString().padLeft(4, '0')}';
  }
}
