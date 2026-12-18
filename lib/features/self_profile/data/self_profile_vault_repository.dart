import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/security/app_providers.dart';
import '../../../core/security/crypto_service.dart';
import '../../../core/security/key_manager.dart';
import '../models/self_profile_bundle.dart';

/// Persists the user's Self Profile encrypted with AES-256-GCM inside the local vault
/// (`encrypted_vault/self_profile_v2.sbp`) without modifying the existing Drift schema.
class SelfProfileVaultRepository {
  static const String _fileName = 'self_profile_v2.sbp';
  static final List<int> _aad = utf8.encode('saakhbahi:self_profile:v1');

  final KeyManager _keyManager;
  final CryptoService _crypto;
  final Future<Directory> Function()? _dirProvider;

  SelfProfileVaultRepository({
    required KeyManager keyManager,
    CryptoService? crypto,
    Future<Directory> Function()? dirProvider,
  })  : _keyManager = keyManager,
        _crypto = crypto ?? CryptoService(),
        _dirProvider = dirProvider;

  Future<File> _resolveFile() async {
    final Directory dir;
    if (_dirProvider != null) {
      dir = await _dirProvider!();
    } else {
      final appDir = await getApplicationDocumentsDirectory();
      dir = Directory(p.join(appDir.path, 'encrypted_vault'));
    }
    if (!await dir.exists()) await dir.create(recursive: true);
    return File(p.join(dir.path, _fileName));
  }

  Future<void> save(SelfProfileBundle bundle) async {
    final key = await _keyManager.getOrCreateAttachmentKey();
    final plaintext = Uint8List.fromList(utf8.encode(jsonEncode(bundle.toJson())));
    final encrypted = await _crypto.encryptAes256Gcm(
      plaintext: plaintext,
      keyBytes: key,
      aad: _aad,
    );
    final file = await _resolveFile();
    await file.writeAsBytes(encrypted, flush: true);
  }

  Future<SelfProfileBundle> load() async {
    final file = await _resolveFile();
    if (!await file.exists()) {
      return SelfProfileBundle.empty();
    }
    final key = await _keyManager.getOrCreateAttachmentKey();
    final cipher = await file.readAsBytes();
    final plaintext = await _crypto.decryptAes256Gcm(
      encryptedBlob: cipher,
      keyBytes: key,
      aad: _aad,
    );
    final decoded = jsonDecode(utf8.decode(plaintext)) as Map<String, dynamic>;
    return SelfProfileBundle.fromJson(decoded);
  }
}

final selfProfileVaultRepositoryProvider =
    Provider<SelfProfileVaultRepository>((ref) {
  return SelfProfileVaultRepository(
    keyManager: ref.watch(keyManagerProvider),
    crypto: ref.watch(cryptoServiceProvider),
  );
});
