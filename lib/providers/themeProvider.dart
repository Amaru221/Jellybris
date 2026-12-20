import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Theme provider supporting System, Light, Dark and AMOLED modes.
class ThemeChangeNotifier extends ChangeNotifier {
  ThemeChangeNotifier(BuildContext context, SharedPreferences prefs) {
    _themeName = (prefs.getString('theme') ?? 'system').toLowerCase();
    if (!const ['system', 'light', 'dark', 'amoled'].contains(_themeName)) {
      _themeName = 'system';
    }
  }

  String _themeName = 'system';

  String get themeName => _themeName;

  ThemeMode get themeMode {
    switch (_themeName) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
      case 'amoled':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  /// Kept for backwards compatibility with older screens.
  ThemeData get getTheme => _themeFor(themeMode);

  ThemeData _themeFor(ThemeMode mode) {
    final brightness = mode == ThemeMode.dark
        ? Brightness.dark
        : mode == ThemeMode.light
            ? Brightness.light
            : WidgetsBinding.instance.platformDispatcher.platformBrightness;
    if (_themeName == 'amoled' && brightness == Brightness.dark) {
      return oledTheme;
    }
    return buildTheme(brightness);
  }

  Future<String> get getThemeName async => displayName;

  String get displayName {
    switch (_themeName) {
      case 'light':
        return 'Light';
      case 'dark':
        return 'Dark';
      case 'amoled':
        return 'Amoled';
      default:
        return 'System';
    }
  }

  set setTheme(String theme) {
    final normalized = theme.toLowerCase();
    _themeName = const ['system', 'light', 'dark', 'amoled'].contains(normalized)
        ? normalized
        : 'system';
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString('theme', _themeName);
    });
    notifyListeners();
  }

  static ThemeData buildTheme(Brightness brightness) {
    final seed = const Color(0xFF00A4DC);
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      secondary: const Color(0xFFAA5CC3),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: brightness == Brightness.dark
          ? const Color(0xFF12141A)
          : const Color(0xFFF6F7FB),
      appBarTheme: AppBarTheme(
        backgroundColor:
            brightness == Brightness.dark ? const Color(0xFF171A22) : null,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: brightness == Brightness.dark
            ? const Color(0xFF1C2029)
            : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: brightness == Brightness.dark
            ? const Color(0xFF1C2029)
            : Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: brightness == Brightness.dark
                ? const Color(0xFF2D3340)
                : const Color(0xFFD7DCE5),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: brightness == Brightness.dark
                ? const Color(0xFF2D3340)
                : const Color(0xFFD7DCE5),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 44),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 44),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: brightness == Brightness.dark
            ? const Color(0xFF2A2F3A)
            : const Color(0xFFE2E6EE),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: brightness == Brightness.dark
            ? const Color(0xFF1C2029)
            : Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // AMOLED theme
  final ThemeData oledTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: Colors.black,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF00A4DC),
      brightness: Brightness.dark,
      secondary: const Color(0xFFAA5CC3),
      surface: Colors.black,
    ),
    primaryColor: Colors.black,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.black,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    cardTheme: const CardThemeData(
      color: Color(0xFF0A0A0A),
      shadowColor: Colors.transparent,
      elevation: 0,
    ),
    cardColor: const Color(0xFF0A0A0A),
    dialogTheme: DialogThemeData(
      backgroundColor: const Color(0xFF101010),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    dividerColor: const Color(0xFF262626),
    drawerTheme: const DrawerThemeData(backgroundColor: Colors.black),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.black,
      selectedItemColor: Colors.blue,
      unselectedItemColor: Colors.white,
    ),
  );
}
