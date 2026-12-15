// Shared test bootstrap: `flutter test` does not bundle the Isar plugin
// library, so Isar's native core must exist in the working directory.
// Copy it from the pub cache when missing (isar.dll on Windows, libisar.so on
// Linux, libisar.dylib on macOS).

import 'dart:io';

import 'package:path/path.dart' as p;

Future<void> ensureIsarNativeLibrary() async {
  final String fileName;
  final String pluginDir;
  if (Platform.isWindows) {
    fileName = 'isar.dll';
    pluginDir = 'windows';
  } else if (Platform.isMacOS) {
    fileName = 'libisar.dylib';
    pluginDir = 'macos';
  } else {
    fileName = 'libisar.so';
    pluginDir = 'linux';
  }

  final destination = File(p.join(Directory.current.path, fileName));
  if (destination.existsSync()) return;

  final candidateCaches = <String>[
    if (Platform.environment['PUB_CACHE'] != null)
      Platform.environment['PUB_CACHE']!,
    if (Platform.isWindows && Platform.environment['LOCALAPPDATA'] != null)
      p.join(Platform.environment['LOCALAPPDATA']!, 'Pub', 'Cache'),
    if (Platform.environment['HOME'] != null)
      p.join(Platform.environment['HOME']!, '.pub-cache'),
    if (Platform.isMacOS && Platform.environment['HOME'] != null)
      p.join(Platform.environment['HOME']!, 'Library', 'Pub', 'Cache'),
  ];

  for (final cache in candidateCaches) {
    final gitCache = Directory(p.join(cache, 'git'));
    if (!gitCache.existsSync()) continue;
    for (final dir in gitCache.listSync().whereType<Directory>()) {
      if (!p.basename(dir.path).startsWith('isar_flutter_libs')) continue;
      final library = File(p.join(dir.path, pluginDir, fileName));
      if (library.existsSync()) {
        await library.copy(destination.path);
        return;
      }
    }
  }
}
