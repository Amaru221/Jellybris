import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/services/tls_policy.dart';

void main() {
  tearDown(TlsPolicy.clear);

  test('self-signed exception only matches the configured Jellyfin host/port',
      () {
    TlsPolicy.configure(
      serverUrl: 'https://jellyfin.home:8920',
      allowSelfSigned: true,
    );
    expect(
      TlsPolicy.acceptsBadCertificate(host: 'jellyfin.home', port: 8920),
      isTrue,
    );
    expect(
      TlsPolicy.acceptsBadCertificate(host: 'JELLYFIN.HOME', port: 8920),
      isTrue,
    );
    expect(
      TlsPolicy.acceptsBadCertificate(host: 'api.github.com', port: 443),
      isFalse,
    );
    expect(
      TlsPolicy.acceptsBadCertificate(host: 'sentry.io', port: 443),
      isFalse,
    );
    expect(
      TlsPolicy.acceptsBadCertificate(host: 'jellyfin.home', port: 443),
      isFalse,
    );
  });

  test('exception is disabled without explicit opt-in or for plain http', () {
    TlsPolicy.configure(
      serverUrl: 'https://jellyfin.home:8920',
      allowSelfSigned: false,
    );
    expect(
      TlsPolicy.acceptsBadCertificate(host: 'jellyfin.home', port: 8920),
      isFalse,
    );

    TlsPolicy.configure(
      serverUrl: 'http://jellyfin.home:8096',
      allowSelfSigned: true,
    );
    expect(
      TlsPolicy.acceptsBadCertificate(host: 'jellyfin.home', port: 8096),
      isFalse,
    );
  });

  test('external URLs require https; only loopback http is allowed for dev',
      () {
    expect(
      TlsPolicy.isExternalUrlAllowed(Uri.parse('https://api.github.com/x')),
      isTrue,
    );
    expect(
      TlsPolicy.isExternalUrlAllowed(Uri.parse('http://api.github.com/x')),
      isFalse,
    );
    expect(
      TlsPolicy.isExternalUrlAllowed(Uri.parse('http://sentry.io/x')),
      isFalse,
    );
    expect(
      TlsPolicy.isExternalUrlAllowed(Uri.parse('http://127.0.0.1:8099/x')),
      isTrue,
    );
    expect(
      TlsPolicy.isExternalUrlAllowed(Uri.parse('http://localhost:8099/x')),
      isTrue,
    );
  });
}
