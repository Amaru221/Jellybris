// TLS policy for Jellybris (D-11, E10-T1).
//
// External services (GitHub updater, Sentry, dictionary/translation/Wikipedia)
// must always use strict TLS. Self-hosted Jellyfin servers may legitimately use
// plain http:// on a LAN or a self-signed certificate, so the certificate
// exception is scoped to the single Jellyfin host/port configured by the user
// and only when the user explicitly accepts it.

import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

const String allowSelfSignedServerCertificatePreference =
    'allowSelfSignedServerCertificate';

class TlsPolicy {
  TlsPolicy._();

  static String? _serverHost;
  static int? _serverPort;
  static bool _allowSelfSigned = false;

  /// Updates the scoped exception for the configured Jellyfin server.
  static void configure({
    required String? serverUrl,
    required bool allowSelfSigned,
  }) {
    final raw = (serverUrl ?? '').trim();
    if (raw.isEmpty) {
      clear();
      return;
    }
    final uri = Uri.tryParse(raw.contains('://') ? raw : 'http://$raw');
    if (uri == null || uri.host.isEmpty) {
      clear();
      return;
    }
    _serverHost = uri.host.toLowerCase();
    _serverPort =
        uri.hasPort ? uri.port : (uri.scheme == 'https' ? 443 : 80);
    _allowSelfSigned = allowSelfSigned && uri.scheme == 'https';
  }

  static void configureFromPreferences(SharedPreferences prefs) {
    configure(
      serverUrl: prefs.getString('server'),
      allowSelfSigned:
          prefs.getBool(allowSelfSignedServerCertificatePreference) ?? false,
    );
  }

  static void clear() {
    _serverHost = null;
    _serverPort = null;
    _allowSelfSigned = false;
  }

  /// Returns true only for the configured Jellyfin server when the user
  /// explicitly accepted a self-signed certificate for it.
  static bool acceptsBadCertificate({required String host, required int port}) {
    if (!_allowSelfSigned) return false;
    final allowedHost = _serverHost;
    final allowedPort = _serverPort;
    if (allowedHost == null || allowedPort == null) return false;
    return host.toLowerCase() == allowedHost && port == allowedPort;
  }

  static bool isLoopbackHost(String host) {
    final normalized = host.toLowerCase();
    return normalized == 'localhost' ||
        normalized == '127.0.0.1' ||
        normalized == '::1';
  }

  /// External service URLs must be https. Plain http is only tolerated for
  /// loopback development/test servers (e.g. the local update mock server).
  static bool isExternalUrlAllowed(Uri uri, {bool allowLoopbackHttp = true}) {
    if (uri.scheme == 'https') return uri.host.isNotEmpty;
    if (uri.scheme == 'http' && allowLoopbackHttp) {
      return isLoopbackHost(uri.host);
    }
    return false;
  }
}

/// Global HttpOverrides that keeps strict TLS for every host except the
/// explicitly configured Jellyfin server (when the user accepted self-signed).
class ScopedServerHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.badCertificateCallback = (cert, host, port) =>
        TlsPolicy.acceptsBadCertificate(host: host, port: port);
    return client;
  }
}
