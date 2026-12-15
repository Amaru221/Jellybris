// Archive extraction helpers.
//
// ZIP/CBZ archives are extracted in pure Dart (package:archive), with
// zip-slip protection. RAR/CBR archives use the native `unrar_file` plugin on
// Android/iOS and the bundled 7-Zip console extractor on Windows/Linux/macOS.

import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:unrar_file/unrar_file.dart';

import '../utils/app_paths.dart';

class ArchiveExtractionException implements Exception {
  final String message;
  const ArchiveExtractionException(this.message);
  @override
  String toString() => message;
}

class ArchiveExtractor {
  /// Extracts a ZIP/CBZ file into [destinationPath].
  static Future<void> extractZip(String archivePath, String destinationPath) async {
    final bytes = await File(archivePath).readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);
    final root = Directory(destinationPath);
    await root.create(recursive: true);
    for (final file in archive) {
      final target = safeChildPath(destinationPath, file.name);
      if (target == null) {
        debugPrint('Skipping unsafe archive entry: ${file.name}');
        continue;
      }
      if (file.isFile) {
        final out = File(target);
        await out.parent.create(recursive: true);
        await out.writeAsBytes(file.content as List<int>, flush: false);
      } else {
        await Directory(target).create(recursive: true);
      }
    }
  }

  /// Extracts a RAR/CBR file into [destinationPath].
  static Future<void> extractRar(String archivePath, String destinationPath) async {
    await Directory(destinationPath).create(recursive: true);
    if (isMobilePlatform) {
      await UnrarFile.extract_rar(archivePath, '$destinationPath/');
      return;
    }

    final extractor = await _findSevenZip();
    if (extractor == null) {
      throw const ArchiveExtractionException(
        'No RAR extractor is available. Reinstall Jellybris or install 7-Zip '
        '(on Linux: sudo apt install 7zip).',
      );
    }
    final result = await Process.run(
      extractor,
      ['x', '-y', '-bd', '-o$destinationPath', archivePath],
      runInShell: false,
    );
    if (result.exitCode != 0) {
      throw ArchiveExtractionException(
        'Could not extract the RAR archive (7-Zip exit code ${result.exitCode}).',
      );
    }
  }

  /// Locates the bundled 7za.exe first, then common system installations.
  static Future<String?> _findSevenZip() async {
    final candidates = <String>[];

    final exeDir = p.dirname(Platform.resolvedExecutable);
    if (Platform.isWindows) {
      // <app>/data/tools/7z.exe (bundled with the Flutter Windows app)
      candidates.add(p.join(exeDir, 'data', 'tools', '7z.exe'));
      candidates.add(p.join(exeDir, 'tools', '7z.exe'));
      candidates.add(p.join(exeDir, 'data', 'tools', '7za.exe'));
      // Repo checkout (used when running `flutter test` from the project root).
      candidates.add(p.join(Directory.current.path, 'windows', 'tools', '7z.exe'));
      if (Platform.environment.containsKey('ProgramFiles')) {
        candidates.add(p.join(
            Platform.environment['ProgramFiles']!, '7-Zip', '7z.exe'));
      }
      if (Platform.environment.containsKey('ProgramFiles(x86)')) {
        candidates.add(p.join(Platform.environment['ProgramFiles(x86)']!,
            '7-Zip', '7z.exe'));
      }
    } else if (Platform.isLinux) {
      // Linux bundles 7-Zip 26.06 as `7zz` (D-07): data/tools/7zz next to the exe.
      candidates.add(p.join(exeDir, 'data', 'tools', '7zz'));
      candidates.add(p.join(exeDir, 'tools', '7zz'));
      candidates.add(p.join(Directory.current.path, 'linux', 'tools', '7zz'));
    }

    // `where` / `which` lookup for a tool installed on PATH.
    final names = Platform.isWindows ? ['7z.exe', '7zr.exe'] : ['7zz', '7z'];
    for (final name in names) {
      final resolved = await _which(name);
      if (resolved != null) candidates.add(resolved);
    }

    for (final candidate in candidates) {
      if (await File(candidate).exists()) return candidate;
    }
    return null;
  }

  static Future<String?> _which(String executable) async {
    try {
      final result = await Process.run(
        Platform.isWindows ? 'where' : 'which',
        [executable],
        runInShell: true,
      );
      if (result.exitCode == 0) {
        final first = (result.stdout as String)
            .split(RegExp(r'\r?\n'))
            .firstWhere((line) => line.trim().isNotEmpty, orElse: () => '')
            .trim();
        if (first.isNotEmpty) return first;
      }
    } catch (_) {
      // Ignore: optional fallback.
    }
    return null;
  }
}
