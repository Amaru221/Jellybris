// Single entry point for credentials stored in the platform secure store
// (Windows Credential Manager, libsecret on Linux, Keychain/Keystore on Apple).

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorageService {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  static Future<void> saveSession({
    required String server,
    required String username,
    required String password,
    required String accessToken,
    required String serverId,
    required String userId,
    required String client,
    required String device,
    required String deviceId,
    required String version,
  }) async {
    final values = <String, String>{
      'server': server,
      'username': username,
      'password': password,
      'accessToken': accessToken,
      'ServerId': serverId,
      'UserId': userId,
      'client': client,
      'device': device,
      'deviceId': deviceId,
      'version': version,
    };
    for (final entry in values.entries) {
      await _storage.write(key: entry.key, value: entry.value);
    }
  }

  static Future<String?> read(String key) => _storage.read(key: key);

  static Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  static Future<void> delete(String key) => _storage.delete(key: key);

  static Future<void> deleteAll() => _storage.deleteAll();
}
