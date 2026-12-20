// Lightweight server reachability probe (E10-T10).
//
// Connectivity plugins can report "none" on LAN-only/VPN/desktop setups even
// when the configured self-hosted Jellyfin server is reachable. The startup
// gate uses this TCP probe as a fallback so a local server is never blocked.

import 'dart:async';
import 'dart:io';

class ServerReachability {
  ServerReachability._();

  static Future<bool> isReachable(
    String? serverUrl, {
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final raw = (serverUrl ?? '').trim();
    if (raw.isEmpty) return false;
    final uri = Uri.tryParse(raw.contains('://') ? raw : 'http://$raw');
    if (uri == null || uri.host.isEmpty) return false;
    final port = uri.hasPort ? uri.port : (uri.scheme == 'https' ? 443 : 80);
    try {
      final socket = await Socket.connect(uri.host, port, timeout: timeout);
      socket.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }
}
