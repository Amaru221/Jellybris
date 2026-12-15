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
import 'dart:ffi' hide Size;
import 'dart:io';
import 'dart:math' as math;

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

typedef _GetSystemMetricsNative = Int32 Function(Int32 index);
typedef _GetSystemMetricsDart = int Function(int index);

/// Size of the primary display in physical pixels (Windows only). Used to
/// pick an initial window size that fits the screen and to center the window,
/// even if Windows remembered an off-screen position from a previous run.
Size _primaryScreenSize() {
  try {
    final user32 = DynamicLibrary.open('user32.dll');
    final getMetrics = user32.lookupFunction<_GetSystemMetricsNative,
        _GetSystemMetricsDart>('GetSystemMetrics');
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
    title: 'JellyBook',
    backgroundColor: const Color(0xFF12141A),
    titleBarStyle: TitleBarStyle.normal,
  );
  await windowManager.waitUntilReadyToShow(options, () async {
    if (Platform.isWindows) {
      await windowManager.setPosition(position);
    }
    await windowManager.show();
    await windowManager.focus();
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
