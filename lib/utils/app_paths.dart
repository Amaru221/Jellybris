// Platform-aware paths and file-name helpers.
//
// Jellybris is based on JellyBook, originally written for Android/iOS, where paths always use
// forward slashes and the application documents directory is the right place
// for downloaded books. On Windows we keep application data (database, logs)
// separate from the user's library and use `package:path` everywhere.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'xdg_paths.dart';

/// Linux application id used by the GTK runner (`APPLICATION_ID`).
const String linuxApplicationId = 'com.amaru221.jellybris';

const String libraryPathPreference = 'libraryPath';
const String defaultLibraryFolderName = 'Jellybris';

bool get isDesktopPlatform =>
    Platform.isWindows || Platform.isLinux || Platform.isMacOS;

bool get isMobilePlatform => Platform.isAndroid || Platform.isIOS;

/// Directory for the Isar database and log files. Never shown to the user as
/// a library location.
Future<Directory> getAppDataDirectory() async {
  if (Platform.isLinux) {
    // path_provider_linux uses $XDG_DATA_HOME/<application-id>; keep an
    // explicit XDG fallback for minimal environments without xdg-user-dirs.
    try {
      return await getApplicationSupportDirectory();
    } catch (e) {
      final env = Platform.environment;
      final base = xdgDataHome(env) ??
          p.posix.join(env['HOME'] ?? Directory.current.path, '.local', 'share');
      return Directory(p.posix.join(base, linuxApplicationId));
    }
  }
  if (isDesktopPlatform) {
    return getApplicationSupportDirectory();
  }
  return getApplicationDocumentsDirectory();
}

/// Default folder where downloaded books are stored.
Future<String> getDefaultLibraryDirectory() async {
  if (isMobilePlatform) {
    return (await getApplicationDocumentsDirectory()).path;
  }
  if (Platform.isLinux) {
    // Prefer the XDG Documents directory (path_provider_linux uses
    // xdg-user-dirs). Fall back to ~/.config/user-dirs.dirs or ~/Documents.
    try {
      final documents = await getApplicationDocumentsDirectory();
      if (documents.path.isNotEmpty) {
        return p.posix.join(documents.path, defaultLibraryFolderName);
      }
    } catch (e) {
      debugPrint('Could not resolve Linux Documents directory via path_provider: $e');
    }
    final env = Platform.environment;
    String? userDirsContent;
    final configHome = xdgConfigHome(env);
    if (configHome != null) {
      try {
        final userDirsFile = File(p.posix.join(configHome, 'user-dirs.dirs'));
        if (await userDirsFile.exists()) {
          userDirsContent = await userDirsFile.readAsString();
        }
      } catch (_) {
        // Ignore malformed or unreadable user-dirs.dirs; use defaults.
      }
    }
    final documents = xdgDocumentsDirectory(
      environment: env,
      userDirsContent: userDirsContent,
    );
    if (documents != null) {
      return p.posix.join(documents, defaultLibraryFolderName);
    }
  }
  final documents = await getApplicationDocumentsDirectory();
  return p.join(documents.path, defaultLibraryFolderName);
}

/// Returns the configured library folder, falling back to Documents/Jellybris.
/// The directory is created if it does not exist.
Future<String> resolveLibraryDirectory() async {
  final prefs = await SharedPreferences.getInstance();
  final configured = prefs.getString(libraryPathPreference);
  final directory = (configured != null && configured.trim().isNotEmpty)
      ? configured.trim()
      : await getDefaultLibraryDirectory();
  await Directory(directory).create(recursive: true);
  return directory;
}

/// Saves a new library folder. Throws if the directory cannot be created.
Future<void> setLibraryDirectory(String directory) async {
  final cleaned = directory.trim();
  if (cleaned.isEmpty) {
    throw ArgumentError('The library folder cannot be empty');
  }
  await Directory(cleaned).create(recursive: true);
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(libraryPathPreference, cleaned);
}

/// Last path segment for both Windows and Unix style server paths.
String remoteBaseName(String remotePath) {
  final parts = remotePath.split(RegExp(r'[\\/]'));
  for (int i = parts.length - 1; i >= 0; i--) {
    if (parts[i].trim().isNotEmpty) return parts[i];
  }
  return '';
}

String fileExtension(String path) {
  final name = remoteBaseName(path);
  final dot = name.lastIndexOf('.');
  if (dot <= 0 || dot == name.length - 1) return '';
  return name.substring(dot + 1).toLowerCase();
}

final RegExp _invalidWindowsChars = RegExp(r'[<>:"/\\|?*\x00-\x1F]');

/// Makes a string safe to use as a file or folder name on Windows, macOS and
/// Linux, while keeping Unicode characters and the extension.
String sanitizeFileName(String input, {String fallback = 'book'}) {
  var name = remoteBaseName(input).trim();

  // Strip characters that are invalid on Windows (and control characters).
  name = name.replaceAll(_invalidWindowsChars, '_');

  // Windows does not allow trailing dots/spaces, and "." / ".." are reserved.
  name = name.replaceAll(RegExp(r'[. ]+$'), '').trim();
  if (name.isEmpty || name == '.' || name == '..') name = fallback;

  // Reserved device names on Windows (CON, PRN, AUX, NUL, COM1.., LPT1..).
  final stem = name.contains('.') ? name.substring(0, name.indexOf('.')) : name;
  final reserved = RegExp(r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])$',
      caseSensitive: false);
  if (reserved.hasMatch(stem.trim())) {
    name = '_$name';
  }

  // Keep paths comfortably below the legacy Windows MAX_PATH limit.
  const maxLength = 120;
  if (name.length > maxLength) {
    final ext = p.extension(name);
    final base = name.substring(0, name.length - ext.length);
    final keepExt = ext.length <= 16 ? ext : '';
    name = base.substring(0, maxLength - keepExt.length) + keepExt;
  }
  return name;
}

/// Legacy helper used by a few upstream screens. It now preserves Unicode and
/// keeps the original extension so files can still be opened by extension.
Future<String> safeFileNameFromTitle(String title) async {
  return sanitizeFileName(title);
}

/// Returns `child` resolved inside `parent`, or null when the result would
/// escape the parent directory (zip-slip protection).
String? safeChildPath(String parent, String child) {
  final normalizedChild = child.replaceAll('\\', '/');
  if (normalizedChild.startsWith('/') ||
      RegExp(r'^[a-zA-Z]:').hasMatch(normalizedChild)) {
    return null;
  }
  final root = p.normalize(p.absolute(parent));
  final target = p.normalize(p.join(root, normalizedChild));
  if (!p.isWithin(root, target) && !p.equals(root, target)) return null;
  return target;
}

/// Natural sort comparator so that "page2" comes before "page10".
int compareNatural(String a, String b) {
  final reg = RegExp(r'(\d+|\D+)');
  final partsA = reg.allMatches(a.toLowerCase()).map((m) => m.group(0)!).toList();
  final partsB = reg.allMatches(b.toLowerCase()).map((m) => m.group(0)!).toList();
  final length = partsA.length < partsB.length ? partsA.length : partsB.length;
  for (int i = 0; i < length; i++) {
    final pa = partsA[i];
    final pb = partsB[i];
    final na = int.tryParse(pa);
    final nb = int.tryParse(pb);
    int cmp;
    if (na != null && nb != null) {
      cmp = na.compareTo(nb);
    } else {
      cmp = pa.compareTo(pb);
    }
    if (cmp != 0) return cmp;
  }
  return partsA.length.compareTo(partsB.length);
}

/// Normalizes a server URL typed by the user:
/// "jellyfin.local:8096/" -> "http://jellyfin.local:8096".
String normalizeServerUrl(String raw) {
  var value = raw.trim();
  if (value.isEmpty) return value;
  if (!RegExp(r'^https?://', caseSensitive: false).hasMatch(value)) {
    value = 'http://$value';
  }
  while (value.endsWith('/')) {
    value = value.substring(0, value.length - 1);
  }
  return value;
}
