import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:jellybris/screens/loginScreen.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/screens/offlineBookReader.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jellybris/l10n/l10n.dart';
import 'package:jellybris/l10n/service_localizations.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/annotation_conflict.dart';
import 'package:jellybris/models/reading_sync_local.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/favorite_local.dart';
import 'package:jellybris/models/folder.dart';
import 'package:jellybris/models/login.dart';
import 'dart:async';
import 'dart:ffi' hide Size;
import 'dart:io';
import 'dart:math' as math;

import 'package:jellybris/l10n/l10n.dart';
import 'package:provider/provider.dart';
import 'package:jellybris/providers/languageProvider.dart';
import 'package:jellybris/providers/themeProvider.dart';
import 'package:jellybris/providers/updateProvider.dart';
import 'package:jellybris/services/download_manager.dart';
import 'package:jellybris/services/profile_manager.dart';
import 'package:jellybris/services/secure_storage_service.dart';
import 'package:jellybris/services/server_reachability.dart';
import 'package:jellybris/services/session_store.dart';
import 'package:jellybris/services/tls_policy.dart';
import 'package:jellybris/services/update_installer.dart';
import 'package:jellybris/services/update_service.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/utils/scroll_behavior.dart';
import 'package:jellybris/variables.dart';
import 'package:jellybris/widgets/updateDialog.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:path/path.dart' as p;
import 'package:window_manager/legacy.dart';

typedef _GetSystemMetricsNative = Int32 Function(Int32 index);
typedef _GetSystemMetricsDart = int Function(int index);

/// Size of the primary display in physical pixels (Windows only). Used to
/// pick an initial window size that fits the screen and to center the window,
/// even if Windows remembered an off-screen position from a previous run.
Size _primaryScreenSize() {
  try {
    final user32 = DynamicLibrary.open('user32.dll');
    final getMetrics =
        user32.lookupFunction<_GetSystemMetricsNative, _GetSystemMetricsDart>(
            'GetSystemMetrics');
    final width = getMetrics(0); // SM_CXSCREEN
    final height = getMetrics(1); // SM_CYSCREEN
    if (width > 0 && height > 0) {
      return Size(width.toDouble(), height.toDouble());
    }
  } catch (e) {
    debugPrint('Could not read primary screen size: $e');
  }
  return const Size(1280, 800);
}

Future<void> _configureDesktopWindow() async {
  if (!isDesktopPlatform) return;
  await windowManager.ensureInitialized();

  double width = 1320;
  double height = 860;
  double minWidth = 960;
  double minHeight = 640;
  Offset position = Offset.zero;
  if (Platform.isWindows) {
    final screen = _primaryScreenSize();
    final maxWidth = math.max(640.0, screen.width - 80);
    final maxHeight = math.max(520.0, screen.height - 80);
    width = math.min(1320.0, maxWidth);
    height = math.min(860.0, maxHeight);
    minWidth = math.min(960.0, width);
    minHeight = math.min(640.0, height);
    // Center on the primary display. Setting this explicitly also recovers
    // from an off-screen position Windows may have remembered for the exe.
    position = Offset(
      math.max(0.0, (screen.width - width) / 2),
      math.max(0.0, (screen.height - height) / 2),
    );
  }

  final options = WindowOptions(
    size: Size(width, height),
    minimumSize: Size(minWidth, minHeight),
    title: 'Jellybris',
    backgroundColor: const Color(0xFF12141A),
    titleBarStyle: TitleBarStyle.normal,
  );
  await windowManager.waitUntilReadyToShow(options, () async {
    if (Platform.isWindows) {
      await windowManager.setPosition(position);
    }
    await windowManager.show();
    await windowManager.focus();
    if (Platform.isLinux) {
      // Center on the current monitor using window_manager's native Linux
      // implementation (no Windows FFI involved).
      await windowManager.center();
    }
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Mobile-only system UI configuration. On Windows this is a no-op.
  if (isMobilePlatform) {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky,
        overlays: [
          SystemUiOverlay.top,
        ]);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: Brightness.dark,
      statusBarIconBrightness: Brightness.light,
    ));
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  await _configureDesktopWindow();

  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final bool useSentry = prefs.getBool("useSentry") ?? false;

  // Strict TLS by default (GitHub, Sentry and external services). Only the
  // explicitly configured Jellyfin server can opt into self-signed certs (D-11).
  HttpOverrides.global = ScopedServerHttpOverrides();

  // Keep the database and logs in the application data folder on desktop so
  // the user's Documents folder only contains the library they chose.
  final Directory dataDir = await getAppDataDirectory();
  await dataDir.create(recursive: true);
  await ProfileManager.instance.initialize(
    baseDataDir: dataDir.path,
    prefs: prefs,
  );
  final activeProfile = ProfileManager.instance.activeProfile;
  if (activeProfile != null) {
    await SessionStore.loadProfileSession(activeProfile.id);
  }
  await SessionStore.loadLegacySecureKeys();
  TlsPolicy.configureFromPreferences(prefs);
  final isar = await ProfileManager.instance.openActiveDatabase(dataDir.path);
  logger.d('App data directory: ${dataDir.path}');

  // Migrate legacy credentials: the password used to live in Isar (Login) and
  // the token in SharedPreferences. Move them to the secure store and remove
  // the plaintext copies (E10-T3).
  final logins = await isar.logins.where().findAll();
  if (logins.isNotEmpty) {
    final legacyPassword = logins[0].password;
    if (SessionStore.password.isEmpty && legacyPassword.isNotEmpty) {
      SessionStore.setPassword(legacyPassword);
      var stored = false;
      try {
        await SecureStorageService.write('password', legacyPassword);
        stored = true;
      } catch (e) { logger.w('Swallowed error in main.dart: $e'); }
      if (activeProfile != null) {
        try {
          await SessionStore.saveProfileSession(
            profileId: activeProfile.id,
            server: activeProfile.server,
            username: activeProfile.username,
            password: legacyPassword,
            accessToken: activeProfile.accessToken,
            serverId: activeProfile.serverId,
            userId: activeProfile.userId,
            client: prefs.getString('client') ?? 'Jellybris',
            device: prefs.getString('device') ?? 'Jellybris',
            deviceId: activeProfile.deviceId,
            version: prefs.getString('version') ?? '',
          );
          stored = true;
        } catch (e) { logger.w('Swallowed error in main.dart: $e'); }
      }
      if (stored) {
        await isar.writeTxn(() async {
          logins[0].password = '';
          await isar.logins.put(logins[0]);
        });
      }
    } else if (legacyPassword.isNotEmpty) {
      await isar.writeTxn(() async {
        logins[0].password = '';
        await isar.logins.put(logins[0]);
      });
    }
  }
  if (prefs.getString('accessToken') != null) {
    await prefs.remove('accessToken');
  }
  if (prefs.getString('password') != null) {
    await prefs.remove('password');
  }

  // Resume queued/incomplete downloads from the previous session.
  unawaited(DownloadManager.instance.init());

  localPath = await resolveLibraryDirectory();
  logStoragePath = p.join(dataDir.path, 'logs');
  await Directory(logStoragePath).create(recursive: true);
  final logFile = File(p.join(dataDir.path, 'jellybris.log'));
  if (!await logFile.exists()) {
    await logFile.create(recursive: true);
  }
  debugPrint("localPath: $localPath");
  logger.i('Library directory: $localPath');

  Future<void> run() async {
    if (logins.isNotEmpty) {
      await prefs.setString("username", logins[0].username);
      runApp(MyApp(
        url: logins[0].serverUrl,
        username: logins[0].username,
        password: SessionStore.password,
        prefs: prefs,
      ));
    } else {
      runApp(MyApp(prefs: prefs));
    }
  }

  if (useSentry) {
    await SentryFlutter.init(
      (options) {
        options.dsn = const String.fromEnvironment('SENTRY_DSN');
        options.tracesSampleRate = 1.0;
      },
      appRunner: run,
    );
  } else {
    await run();
  }
}

class MyApp extends StatelessWidget {
  final String? url;
  final String? username;
  final String? password;
  final SharedPreferences prefs;

  const MyApp({
    Key? key,
    this.url,
    this.username,
    this.password,
    required this.prefs,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<LocaleChangeNotifier>(
            create: (context) => LocaleChangeNotifier(context, prefs)),
        ChangeNotifierProvider<ThemeChangeNotifier>(
            create: (context) => ThemeChangeNotifier(context, prefs)),
        ChangeNotifierProvider<UpdateChangeNotifier>(
          create: (context) {
            final service = UpdateService();
            final controller = UpdateChangeNotifier(
              service: service,
              installer: UpdateInstaller(service),
              prefs: prefs,
            );
            controller.loadCurrentVersion();
            return controller;
          },
        ),
      ],
      builder: (context, _) {
        return Consumer2<LocaleChangeNotifier, ThemeChangeNotifier>(
            builder: (context, localeChangeNotifier, themeChangeNotifier, _) {
          return MaterialApp(
            title: 'Jellybris',
            debugShowCheckedModeBanner: false,
            scrollBehavior: const DeskScrollBehavior(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: localeChangeNotifier.locale,
            theme: ThemeChangeNotifier.buildTheme(Brightness.light),
            darkTheme: themeChangeNotifier.themeName == 'amoled'
                ? themeChangeNotifier.oledTheme
                : ThemeChangeNotifier.buildTheme(Brightness.dark),
            themeMode: themeChangeNotifier.themeMode,
            builder: (context, child) {
              ServiceLocalizations.current = AppLocalizations.of(context);
              return child ?? const SizedBox.shrink();
            },
            home: _StartupGate(
              url: url,
              username: username,
              password: password,
              prefs: prefs,
            ),
          );
        });
      },
    );
  }
}

class _StartupGate extends StatefulWidget {
  final String? url;
  final String? username;
  final String? password;
  final SharedPreferences prefs;

  const _StartupGate({
    this.url,
    this.username,
    this.password,
    required this.prefs,
  });

  @override
  State<_StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<_StartupGate> {
  bool? _online;

  @override
  void initState() {
    super.initState();
    _check();
    _scheduleUpdateNotice();
  }

  void _scheduleUpdateNotice() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!mounted || _online == false) return;
      final updater = Provider.of<UpdateChangeNotifier>(context, listen: false);
      await updater.check();
      if (!mounted) return;
      if (updater.shouldPromptOnStartup()) {
        await showUpdateAvailableDialog(context, updater, atStartup: true);
      }
    });
  }

  Future<void> _check() async {
    List<ConnectivityResult> result;
    try {
      result = await Connectivity().checkConnectivity();
    } catch (e) {
      logger.w('Connectivity check failed; assuming online: $e');
      result = const [ConnectivityResult.other];
    }
    var online = !result.contains(ConnectivityResult.none);
    if (!online) {
      // A LAN-only/self-hosted server may be reachable even when the OS
      // connectivity plugin reports no internet connection.
      final server =
          (widget.prefs.getString('server') ?? widget.url ?? '').trim();
      if (server.isNotEmpty) {
        online = await ServerReachability.isReachable(server);
        if (online) {
          logger.i('Configured server reachable despite connectivity=none');
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _online = online;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_online == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_online == false) {
      return OfflineBookReader(
        prefs: widget.prefs,
        onOnline: () {
          _check();
        },
        onOpenLogin: () {
          if (mounted) setState(() => _online = true);
        },
      );
    }
    return LoginScreen(
      url: widget.url,
      username: widget.username,
      password: widget.password,
    );
  }
}
