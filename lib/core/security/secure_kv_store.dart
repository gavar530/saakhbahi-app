import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstraction over Android Keystore-backed key-value storage so unit tests
/// can swap in an in-memory implementation cleanly without mocking platform channels.
abstract class SecureKvStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Production implementation backed by Android Keystore (RSA-OAEP + AES-GCM)
/// via flutter_secure_storage 11.x.
class KeystoreSecureKvStore implements SecureKvStore {
  final FlutterSecureStorage _storage;

  KeystoreSecureKvStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(
                storageNamespace: 'saakhbahi_keystore_v1',
                migrateOnAlgorithmChange: true,
                migrateWithBackup: true,
              ),
            );

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}
