// In-memory session plus secure-store persistence for credentials (E10-T3).
//
// Access tokens and passwords must never be written to SharedPreferences,
// the profile registry JSON, Isar or the download queue. They are kept in
// memory for the running process and persisted only through
// SecureStorageService. The legacy SharedPreferences token is read as a
// migration fallback and removed after the first successful load.

import 'package:shared_preferences/shared_preferences.dart';

import 'package:jellybris/services/secure_storage_service.dart';
import 'package:jellybris/variables.dart';

class SessionStore {
  SessionStore._();

  static String _accessToken = '';
  static String _password = '';

  static String get accessToken => _accessToken;
  static String get password => _password;
  static bool get hasToken => _accessToken.trim().isNotEmpty;

  static void setSession({String? accessToken, String? password}) {
    if (accessToken != null) _accessToken = accessToken.trim();
    if (password != null) _password = password;
  }

  static void setAccessToken(String token) => _accessToken = token.trim();

  static void setPassword(String password) => _password = password;

  static void clear() {
    _accessToken = '';
    _password = '';
  }

  /// Returns the active token. Falls back to the legacy SharedPreferences key
  /// only for migration/tests when no in-memory session exists yet.
  static String tokenFromPreferences(SharedPreferences prefs) {
    if (_accessToken.isNotEmpty) return _accessToken;
    return (prefs.getString('accessToken') ?? '').trim();
  }

  static Future<void> loadProfileSession(String profileId) async {
    try {
      final session = await SecureStorageService.readProfileSession(profileId);
      if (session.isNotEmpty) {
        final token = (session['accessToken'] ?? '').trim();
        if (token.isNotEmpty) _accessToken = token;
        final password = session['password'] ?? '';
        if (password.isNotEmpty) _password = password;
      }
    } catch (_) {
      // Secure storage unavailable (e.g. tests/headless): keep memory state.
    }
  }

  static Future<void> loadLegacySecureKeys() async {
    try {
      if (_accessToken.isEmpty) {
        final token = await SecureStorageService.read('accessToken');
        if (token != null && token.trim().isNotEmpty) {
          _accessToken = token.trim();
        }
      }
      if (_password.isEmpty) {
        final password = await SecureStorageService.read('password');
        if (password != null && password.isNotEmpty) _password = password;
      }
    } catch (e) { logger.w('Swallowed error in session_store.dart: $e'); }
  }

  static Future<void> saveProfileSession({
    required String profileId,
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
    if (accessToken.trim().isNotEmpty) _accessToken = accessToken.trim();
    if (password.isNotEmpty) _password = password;
    try {
      await SecureStorageService.saveProfileSession(
        profileId,
        server: server,
        username: username,
        password: password,
        accessToken: accessToken,
        serverId: serverId,
        userId: userId,
        client: client,
        device: device,
        deviceId: deviceId,
        version: version,
      );
    } catch (e) { logger.w('Swallowed error in session_store.dart: $e'); }
  }

  static Future<void> deleteProfileSession(String profileId) async {
    try {
      await SecureStorageService.deleteProfileSession(profileId);
    } catch (e) { logger.w('Swallowed error in session_store.dart: $e'); }
  }

  static Future<void> clearSecureSession({String? profileId}) async {
    clear();
    if (profileId != null) {
      await deleteProfileSession(profileId);
    }
    try {
      await SecureStorageService.deleteSession();
    } catch (e) { logger.w('Swallowed error in session_store.dart: $e'); }
  }
}
