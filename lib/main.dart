import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:jellybook/screens/loginScreen.dart';
import 'package:isar/isar.dart';
import 'package:jellybook/screens/offlineBookReader.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jellybook/models/entry.dart';
import 'package:jellybook/models/folder.dart';
import 'package:jellybook/models/login.dart';
import 'dart:io';

import 'package:jellybook/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:jellybook/providers/languageProvider.dart';
import 'package:jellybook/providers/themeProvider.dart';
import 'package:jellybook/utils/app_paths.dart';
import 'package:jellybook/utils/scroll_behavior.dart';
import 'package:jellybook/variables.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:path/path.dart' as p;
import 'package:window_manager/legacy.dart';
import 'package:window_manager/window_manager.dart' as wm;

Future<String> get _localPath async {
  // Library folder where downloaded books are stored.
  return resolveLibraryDirectory();
}

Future<void> migrateToNewVersion() async {
  // Android-only migration of the old application id folder.
  if (!Platform.isAndroid) return;
  final current = await getExternalStorageDirectory() ??
      await getApplicationDocumentsDirectory();
  final oldPath = Directory(current.path
      .replaceFirst("com.KaraWilson.JellyBook", "com.example.jellybook"));
  if (await oldPath.exists()) {
    moveFilesRecursive(oldPath);
    oldPath.deleteSync(recursive: true);
  }
}

void moveFilesRecursive(Directory dir) {
  dir.listSync().forEach((element) {
    if (element is File) {
      element.copySync(element.path
          .replaceFirst("com.example.jellybook", "com.KaraWilson.JellyBook"));
      element.deleteSync();
    } else if (element is Directory) {
      moveFilesRecursive(element);
    }
  });
}

Future<void> _configureDesktopWindow() async {
  if (!isDesktopPlatform) return;
  await windowManager.ensureInitialized();
  // Do not use WindowOptions.center: the legacy window_manager centering can
  // place the window off-screen on multi-monitor / DPI-scaled setups. Let
  // Windows choose the initial position, then just show and focus the window.
  const options = WindowOptions(
    size: Size(1320, 860),
    minimumSize: Size(960, 640),
    title: 'JellyBook',
    backgroundColor: Color(0xFF12141A),
    titleBarStyle: TitleBarStyle.normal,
  );
  await windowManager.waitUntilReadyToShow(options, () async {
    await windowManager.show();
    await windowManager.focus();
    // Center with the native API (the legacy center option can misplace the
    // window on multi-monitor/DPI-scaled desktops).
    try {
      wm.WindowManager.instance.getCurrent()?.center();
    } catch (e) {
      debugPrint('Could not center window: $e');
    }
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Mobile-only system UI configuration. On Windows this is a no-op.
  if (isMobilePlatform) {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky, overlays: [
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

  if (Platform.isAndroid) {
    await migrateToNewVersion();
  }

  await _configureDesktopWindow();

  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final bool useSentry = prefs.getBool("useSentry") ?? false;

  // Allow self-signed certificates (common for home Jellyfin servers).
  HttpOverrides.global = MyHttpOverrides();

  // Keep the database and logs in the application data folder on desktop so
  // the user's Documents folder only contains the library they chose.
  final Directory dataDir = await getAppDataDirectory();
  await dataDir.create(recursive: true);
  final isar = await Isar.open([EntrySchema, FolderSchema, LoginSchema],
      directory: dataDir.path);
  logger.d('App data directory: ${dataDir.path}');

  localPath = await _localPath;
  logStoragePath = p.join(dataDir.path, 'logs');
  await Directory(logStoragePath).create(recursive: true);
  final logFile = File(p.join(dataDir.path, 'jellybook.log'));
  if (!await logFile.exists()) {
    await logFile.create(recursive: true);
  }
  debugPrint("localPath: $localPath");
  logger.i('Library directory: $localPath');

  final logins = await isar.logins.where().findAll();

  Future<void> run() async {
    if (logins.isNotEmpty) {
      prefs.setString("username", logins[0].username);
      runApp(MyApp(
        url: logins[0].serverUrl,
        username: logins[0].username,
        password: logins[0].password,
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
      ],
      builder: (context, _) {
        return Consumer2<LocaleChangeNotifier, ThemeChangeNotifier>(
            builder: (context, localeChangeNotifier, themeChangeNotifier, _) {
          return MaterialApp(
            title: 'JellyBook',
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
  }

  Future<void> _check() async {
    List<ConnectivityResult> result;
    try {
      result = await Connectivity().checkConnectivity();
    } catch (_) {
      result = const [ConnectivityResult.other];
    }
    if (!mounted) return;
    setState(() {
      _online = !result.contains(ConnectivityResult.none);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_online == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_online == false) {
      return OfflineBookReader(prefs: widget.prefs);
    }
    return LoginScreen(
      url: widget.url,
      username: widget.username,
      password: widget.password,
    );
  }
}

class MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    HttpClient client = super.createHttpClient(context);
    client.badCertificateCallback =
        (X509Certificate cert, String host, int port) => true;
    return client;
  }
}
