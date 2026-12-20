// Login screen: connects to a Jellyfin server or opens the offline reader.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:jellybris/providers/login.dart';
import 'package:jellybris/screens/homeScreen.dart';
import 'package:jellybris/screens/offlineBookReader.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/services/profile_manager.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/services/reader_settings_controller.dart';
import 'package:jellybris/services/tls_policy.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jellybris/variables.dart';

class LoginScreen extends StatefulWidget {
  final String? url;
  final String? username;
  final String? password;

  const LoginScreen({super.key, this.url, this.username, this.password});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _url = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _focusNodePassword = FocusNode();
  bool _passwordVisible = false;
  bool _allowSelfSigned = false;
  bool _loading = false;
  String _error = '';
  SharedPreferences? prefs;

  bool get _hasSavedCredentials =>
      (widget.url ?? '').isNotEmpty && (widget.username ?? '').isNotEmpty;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((value) {
      if (!mounted) return;
      setState(() {
        prefs = value;
        _allowSelfSigned =
            value.getBool(allowSelfSignedServerCertificatePreference) ?? false;
      });
      if (_hasSavedCredentials) {
        _url.text = widget.url!;
        _username.text = widget.username!;
        _password.text = widget.password ?? '';
        setState(() => _loading = true);
        WidgetsBinding.instance.addPostFrameCallback((_) => _connect());
      }
    });
  }

  @override
  void dispose() {
    _url.dispose();
    _username.dispose();
    _password.dispose();
    _focusNodePassword.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    if (!_loading) {
      setState(() {
        _loading = true;
        _error = '';
      });
    }
    FocusScope.of(context).unfocus();
    final sharedPrefsForTls = await SharedPreferences.getInstance();
    await sharedPrefsForTls.setBool(
        allowSelfSignedServerCertificatePreference, _allowSelfSigned);
    final value = await LoginProvider.loginStatic(
      _url.text,
      _username.text,
      context,
      password: _password.text,
      allowSelfSigned: _allowSelfSigned,
    );
    if (!mounted) return;
    if (value == 'true') {
      try {
        final sharedPrefs = await SharedPreferences.getInstance();
        final dataDir = await getAppDataDirectory();
        await ProfileManager.instance.onLoginSuccess(
          prefs: sharedPrefs,
          baseDataDir: dataDir.path,
          password: _password.text,
          device: sharedPrefs.getString('device') ?? 'Jellybris',
        );
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _error = 'No se pudo preparar el perfil local: $e';
          _loading = false;
        });
        return;
      }
      if (!mounted) return;
      unawaited(AnnotationSyncController.instance.onLogin());
      unawaited(ReadingSyncController.instance.onLogin());
      unawaited(ReaderSettingsController.instance.onLogin());
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => HomeScreen()),
        (route) => false,
      );
    } else {
      setState(() {
        _error = value;
        _loading = false;
      });
    }
  }

  Future<void> _openOffline() async {
    final sharedPrefs = prefs ?? await SharedPreferences.getInstance();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (context) => OfflineBookReader(prefs: sharedPrefs)));
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isWide = MediaQuery.of(context).size.width >= 900;

    final form = Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: AutofillGroup(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                loc?.connect ?? 'Connect',
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                'Jellyfin',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 22),
              TextField(
                key: const Key('urlField'),
                controller: _url,
                enabled: !_loading,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.url],
                decoration: InputDecoration(
                  labelText: loc?.pageLoginAddress ?? 'Web Address',
                  hintText: 'http://192.168.1.10:8096',
                  prefixIcon: const Icon(Icons.dns_outlined),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                key: const Key('allowSelfSignedSwitch'),
                contentPadding: EdgeInsets.zero,
                value: _allowSelfSigned,
                onChanged: _loading
                    ? null
                    : (value) => setState(() => _allowSelfSigned = value),
                title: Text(
                  Localizations.localeOf(context).languageCode == 'es'
                      ? 'Aceptar certificado autofirmado (HTTPS)'
                      : 'Accept self-signed certificate (HTTPS)',
                ),
                subtitle: Text(
                  Localizations.localeOf(context).languageCode == 'es'
                      ? 'Solo para este servidor Jellyfin. Los servicios externos mantienen TLS estricto.'
                      : 'Only for this Jellyfin server. External services keep strict TLS.',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('usernameField'),
                controller: _username,
                enabled: !_loading,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                decoration: InputDecoration(
                  labelText: loc?.pageLoginUsername ?? 'Username',
                  prefixIcon: const Icon(Icons.person_outline),
                ),
                onSubmitted: (_) => _focusNodePassword.requestFocus(),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('passwordField'),
                controller: _password,
                focusNode: _focusNodePassword,
                enabled: !_loading,
                obscureText: !_passwordVisible,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onSubmitted: (_) => _loading ? null : _connect(),
                decoration: InputDecoration(
                  labelText: loc?.pageLoginPassword ?? 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip:
                        _passwordVisible ? 'Hide password' : 'Show password',
                    icon: Icon(_passwordVisible
                        ? Icons.visibility
                        : Icons.visibility_off),
                    onPressed: () =>
                        setState(() => _passwordVisible = !_passwordVisible),
                  ),
                ),
              ),
              if (_error.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.error_outline,
                          color: theme.colorScheme.onErrorContainer, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error,
                          key: const Key('loginError'),
                          style: TextStyle(
                              color: theme.colorScheme.onErrorContainer),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('connectButton'),
                onPressed: _loading ? null : _connect,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_loading)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      const Icon(Icons.login),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        loc?.connect ?? 'Connect',
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                key: const Key('offlineButton'),
                onPressed: _loading ? null : _openOffline,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.cloud_off_outlined),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        loc?.pageLoginOfflineReader ?? 'Offline Reader',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: isWide
                ? Row(
                    children: [
                      Expanded(child: _branding(context, large: true)),
                      const SizedBox(width: 48),
                      SizedBox(width: 420, child: form),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _branding(context, large: false),
                      const SizedBox(height: 24),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: form,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _branding(BuildContext context, {required bool large}) {
    final theme = Theme.of(context);
    final loc = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          large ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Image.asset(
          'assets/images/logo_512.png',
          width: large ? 132 : 96,
          height: large ? 132 : 96,
        ),
        const SizedBox(height: 18),
        Text(
          'Jellybris',
          textAlign: large ? TextAlign.left : TextAlign.center,
          style: TextStyle(
            fontSize: large ? 52 : 38,
            fontWeight: FontWeight.bold,
            letterSpacing: -1,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          large
              ? (Localizations.localeOf(context).languageCode == 'es'
                  ? 'Tu biblioteca de Jellyfin, nativa en Windows.\nLee ebooks, cómics y PDFs, y escucha audiolibros.'
                  : 'Your Jellyfin library, native on Windows.\nRead ebooks, comics and PDFs, and listen to audiobooks.')
              : (loc?.appName ?? 'Jellybris'),
          textAlign: large ? TextAlign.left : TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}
