import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/security/crypto_service.dart';
import '../../core/security/key_manager.dart';

/// Represents a phonebook contact cached locally in encrypted form ONLY.
/// Never shared externally and NEVER included in `.sbak` backups unless the
/// user explicitly promotes this contact to a ledger `Person` with transactions.
class CachedPhoneContact {
  final String deviceContactId;
  final String displayName;
  final String? primaryPhone;
  final String? email;

  const CachedPhoneContact({
    required this.deviceContactId,
    required this.displayName,
    this.primaryPhone,
    this.email,
  });

  Map<String, dynamic> toJson() => {
        'id': deviceContactId,
        'name': displayName,
        'phone': primaryPhone,
        'email': email,
      };

  factory CachedPhoneContact.fromJson(Map<String, dynamic> map) {
    return CachedPhoneContact(
      deviceContactId: map['id'] as String,
      displayName: map['name'] as String,
      primaryPhone: map['phone'] as String?,
      email: map['email'] as String?,
    );
  }
}

/// Local-only AES-256-GCM encrypted vault for imported device contacts.
/// Stored completely outside `AppDatabase` (`contacts_cache_never_backup.sbc`),
/// guaranteeing that raw phonebook contacts NEVER enter `.sbak` backups or `.sbahi` shares.
class EncryptedContactsVault {
  static const String _fileName = 'contacts_cache_never_backup.sbc';
  static final List<int> _aad =
      utf8.encode('saakhbahi:device_contacts_local_only:v1');

  final KeyManager _keyManager;
  final CryptoService _crypto;
  final Future<Directory> Function()? _dirProvider;

  EncryptedContactsVault({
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
      dir = Directory(p.join(appDir.path, 'local_ephemeral_contacts'));
    }
    if (!await dir.exists()) await dir.create(recursive: true);
    return File(p.join(dir.path, _fileName));
  }

  Future<void> saveContacts(List<CachedPhoneContact> contacts) async {
    final key = await _keyManager.getOrCreateAttachmentKey();
    final payload = jsonEncode(contacts.map((c) => c.toJson()).toList());
    final encrypted = await _crypto.encryptAes256Gcm(
      plaintext: Uint8List.fromList(utf8.encode(payload)),
      keyBytes: key,
      aad: _aad,
    );
    final file = await _resolveFile();
    await file.writeAsBytes(encrypted, flush: true);
  }

  Future<List<CachedPhoneContact>> loadContacts() async {
    final file = await _resolveFile();
    if (!await file.exists()) return const [];
    final key = await _keyManager.getOrCreateAttachmentKey();
    final cipher = await file.readAsBytes();
    final plaintext = await _crypto.decryptAes256Gcm(
      encryptedBlob: cipher,
      keyBytes: key,
      aad: _aad,
    );
    final list = jsonDecode(utf8.decode(plaintext)) as List;
    return list
        .map((e) => CachedPhoneContact.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> clearCache() async {
    final file = await _resolveFile();
    if (await file.exists()) await file.delete();
  }
}
