// Shared download cache across profiles on the same device.
//
// Physical files live once in:
//   <shared_root>/<serverKey>/<entryId>/
// Each profile keeps only its own Isar reference (Entry.downloaded +
// folderPath/filePath) and a lightweight reference in `.refs.json` so a book
// downloaded by several profiles is never stored twice. Files are deleted only
// when the last profile releases its reference.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/services/download_preparer.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/variables.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

const String sharedDownloadCachePathPreference = 'sharedDownloadCachePath';
const String _refsFileName = '.refs.json';

class SharedCachedDownload {
  final String folderPath;
  final String filePath;
  const SharedCachedDownload(
      {required this.folderPath, required this.filePath});
}

class _RefsReadResult {
  final Map<String, List<String>> refs;
  final bool exists;
  final bool corrupt;

  const _RefsReadResult(
    this.refs, {
    required this.exists,
    required this.corrupt,
  });
}

class SharedDownloadCache {
  SharedDownloadCache._();

  static final SharedDownloadCache instance = SharedDownloadCache._();

  /// Test override for the shared cache root.
  static String? rootOverride;

  Future<String> rootDirectory() async {
    final override = rootOverride;
    if (override != null && override.trim().isNotEmpty) {
      return override;
    }
    final prefs = await SharedPreferences.getInstance();
    final configured =
        (prefs.getString(sharedDownloadCachePathPreference) ?? '').trim();
    String base;
    try {
      base = await getDefaultLibraryDirectory();
    } catch (_) {
      base = (prefs.getString(libraryPathPreference) ?? '').trim();
      if (base.isEmpty) {
        try {
          base = (await getAppDataDirectory()).path;
        } catch (_) {
          base = Directory.current.path;
        }
      }
    }
    return configured.isNotEmpty
        ? configured
        : p.join(base, 'shared_downloads');
  }

  Future<void> setRootDirectory(String directory) async {
    final cleaned = directory.trim();
    if (cleaned.isEmpty) {
      throw ArgumentError('The shared download folder cannot be empty');
    }
    await Directory(cleaned).create(recursive: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(sharedDownloadCachePathPreference, cleaned);
  }

  String _serverKey(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isNotEmpty) {
      final safe = cleaned
          .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
          .replaceAll(RegExp(r'_+'), '_');
      final short = safe.length > 32 ? safe.substring(0, 32) : safe;
      if (short.isNotEmpty && short != '_') return short;
    }
    return 'local';
  }

  /// Server-scoped directory shared by every profile signed into the server.
  Future<String> serverDirectory() async {
    final prefs = await SharedPreferences.getInstance();
    final serverId = (prefs.getString('ServerId') ?? '').trim();
    final server = (prefs.getString('server') ?? '').trim();
    final raw = serverId.isNotEmpty ? serverId : server;
    String key = _serverKey(raw);
    if (serverId.isEmpty && server.isNotEmpty) {
      // Stable short hash avoids collisions between different host names.
      final digest =
          sha1.convert(utf8.encode(server)).toString().substring(0, 8);
      key = '${key}_$digest';
    }
    final dir = p.join(await rootDirectory(), key);
    await Directory(dir).create(recursive: true);
    return dir;
  }

  Future<String> currentProfileId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final active =
          (prefs.getString('jellybris.profiles.active') ?? '').trim();
      if (active.isNotEmpty) return active;
      final userId = (prefs.getString('UserId') ?? '').trim();
      return userId.isEmpty ? 'default' : userId;
    } catch (_) {
      return 'default';
    }
  }

  Future<File> _refsFile() async =>
      File(p.join(await rootDirectory(), _refsFileName));

  Future<void> _refsChain = Future<void>.value();

  /// Serializes read-modify-write operations on `.refs.json` so concurrent
  /// downloads/releases cannot lose profile references (E10-T6).
  Future<T> _withRefsLock<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _refsChain = _refsChain.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, s) {
        completer.completeError(e, s);
      }
    });
    return completer.future;
  }

  Future<_RefsReadResult> _readRefsDetailed() async {
    try {
      final file = await _refsFile();
      if (!await file.exists()) {
        return _RefsReadResult(<String, List<String>>{},
            exists: false, corrupt: false);
      }
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        return _RefsReadResult(<String, List<String>>{},
            exists: true, corrupt: true);
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return _RefsReadResult(<String, List<String>>{},
            exists: true, corrupt: true);
      }
      final result = <String, List<String>>{};
      decoded.forEach((key, value) {
        if (value is List) {
          result[key.toString()] = value.map((e) => e.toString()).toList();
        }
      });
      return _RefsReadResult(result, exists: true, corrupt: false);
    } catch (e) {
      logger.w('Could not read shared download references: $e');
      return _RefsReadResult(<String, List<String>>{},
          exists: true, corrupt: true);
    }
  }

  Future<void> _backupCorruptRefs() async {
    try {
      final file = await _refsFile();
      if (!await file.exists()) return;
      final backup =
          File('${file.path}.corrupt-${DateTime.now().millisecondsSinceEpoch}');
      await file.rename(backup.path);
    } catch (e) {
      logger.w('Could not back up corrupt shared download references: $e');
    }
  }

  Future<void> _writeRefs(Map<String, List<String>> refs) async {
    final file = await _refsFile();
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(refs), flush: true);
    try {
      if (await file.exists()) await file.delete();
      await tmp.rename(file.path);
    } catch (_) {
      await file.writeAsString(jsonEncode(refs), flush: true);
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (e) {
        logger.w('Swallowed error in shared_download_cache.dart: $e');
      }
    }
  }

  Future<void> addReference(String targetDir, {String? profileId}) async {
    if (targetDir.trim().isEmpty) return;
    final normalized = p.normalize(targetDir);
    final pid = profileId ?? await currentProfileId();
    await _withRefsLock(() async {
      final read = await _readRefsDetailed();
      if (read.corrupt) {
        // Preserve the corrupt file for diagnosis and start a fresh registry;
        // release() is conservative while the registry is missing/corrupt.
        await _backupCorruptRefs();
      }
      final refs = read.corrupt ? <String, List<String>>{} : read.refs;
      final set = refs.putIfAbsent(normalized, () => <String>[]);
      if (!set.contains(pid)) {
        set.add(pid);
        await _writeRefs(refs);
      }
    });
  }

  Future<bool> hasOtherReferences(String targetDir, String profileId) async {
    final normalized = p.normalize(targetDir);
    return _withRefsLock(() async {
      final read = await _readRefsDetailed();
      if (read.corrupt) return true;
      final set = read.refs[normalized];
      if (set == null) return false;
      return set.any((id) => id != profileId);
    });
  }

  /// Returns true when the given path points to an existing, non-empty file.
  static Future<bool> _isNonEmptyFile(String filePath) async {
    if (filePath.trim().isEmpty) return false;
    try {
      final file = File(filePath);
      if (!await file.exists()) return false;
      return await file.length() > 0;
    } catch (_) {
      return false;
    }
  }

  /// Returns true when [folderPath] exists and contains at least one
  /// non-empty file (used to avoid marking missing/empty downloads as valid).
  static Future<bool> hasNonEmptyFileInFolder(String folderPath) async {
    if (folderPath.trim().isEmpty) return false;
    try {
      final directory = Directory(folderPath);
      if (!await directory.exists()) return false;
      await for (final entity
          in directory.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          try {
            if (await entity.length() > 0) return true;
          } catch (e) {
            logger.w('Swallowed error in shared_download_cache.dart: $e');
          }
        }
      }
    } catch (e) {
      logger.w('Swallowed error in shared_download_cache.dart: $e');
    }
    return false;
  }

  /// Validates a downloaded entry: either its file exists and is non-empty, or
  /// its folder contains non-empty files (for extracted archives).
  static Future<bool> isValidDownload({
    required String folderPath,
    String filePath = '',
  }) async {
    if (await _isNonEmptyFile(filePath)) return true;
    return hasNonEmptyFileInFolder(folderPath);
  }

  Map<String, String> _mappedPaths(Entry entry, String canonicalDir) {
    final oldDir =
        entry.folderPath.isNotEmpty ? p.normalize(entry.folderPath) : '';
    final oldFile =
        entry.filePath.isNotEmpty ? p.normalize(entry.filePath) : '';
    String newFile = '';
    if (oldFile.isNotEmpty) {
      if (oldDir.isNotEmpty &&
          (p.isWithin(oldDir, oldFile) || p.equals(oldDir, oldFile))) {
        final rel = p.relative(oldFile, from: oldDir);
        newFile = p.join(canonicalDir, rel);
      } else {
        newFile = p.join(p.dirname(canonicalDir), p.basename(oldFile));
      }
    }
    return {'dir': canonicalDir, 'file': newFile};
  }

  /// Finds an already cached copy for a book (for example downloaded by another
  /// profile) without touching the network. Only returns a download when the
  /// target file (or an extracted folder with content) actually exists and is
  /// non-empty (E10-T6).
  Future<SharedCachedDownload?> findCachedDownload({
    required String entryId,
    required String title,
    String remoteName = '',
  }) async {
    try {
      final serverDir = await serverDirectory();
      final targetDir = p.join(serverDir, downloadFolderName(entryId, title));
      final directory = Directory(targetDir);
      if (!await directory.exists()) return null;
      final safeName = remoteName.trim().isNotEmpty
          ? sanitizeFileName(remoteName)
          : sanitizeFileName(title);
      final candidateInside = p.join(targetDir, safeName);
      if (await _isNonEmptyFile(candidateInside)) {
        return SharedCachedDownload(
          folderPath: targetDir,
          filePath: candidateInside,
        );
      }
      // Archives (CBZ/CBR) keep the archive file next to the extracted folder.
      final candidateSibling = p.join(p.dirname(targetDir), safeName);
      if (await _isNonEmptyFile(candidateSibling) &&
          await hasNonEmptyFileInFolder(targetDir)) {
        return SharedCachedDownload(
          folderPath: targetDir,
          filePath: candidateSibling,
        );
      }
      // Fallback: accept any non-empty file inside the folder (e.g. when the
      // server used a different Content-Disposition file name).
      await for (final entity
          in directory.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          try {
            if (await entity.length() > 0) {
              return SharedCachedDownload(
                folderPath: targetDir,
                filePath: entity.path,
              );
            }
          } catch (e) {
            logger.w('Swallowed error in shared_download_cache.dart: $e');
          }
        }
      }
      return null;
    } catch (e) {
      logger.w('Could not inspect shared download cache: $e');
      return null;
    }
  }

  Future<String> _findFileInDirectory(
    String directoryPath, {
    String preferredName = '',
    List<String> preferredExtensions = const [],
  }) async {
    if (directoryPath.trim().isEmpty) return '';
    try {
      final directory = Directory(directoryPath);
      if (!await directory.exists()) return '';
      final files = <File>[];
      await for (final entity
          in directory.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          try {
            if (await entity.length() > 0) files.add(entity);
          } catch (_) {}
        }
      }
      if (files.isEmpty) return '';
      final preferred = preferredName.trim().toLowerCase();
      if (preferred.isNotEmpty) {
        for (final file in files) {
          if (p.basename(file.path).toLowerCase() == preferred) {
            return file.path;
          }
        }
      }
      for (final extension in preferredExtensions) {
        final ext = extension.toLowerCase().replaceFirst('.', '');
        if (ext.isEmpty) continue;
        for (final file in files) {
          if (p.extension(file.path).toLowerCase() == '.$ext') {
            return file.path;
          }
        }
      }
      files.sort((a, b) => a.path.compareTo(b.path));
      return files.first.path;
    } catch (e) {
      logger.w('Could not inspect download directory $directoryPath: $e');
      return '';
    }
  }

  /// Resolves the real file for a downloaded entry, repairing old entries
  /// whose `folderPath`/`filePath` were lost (for example after an app update
  /// or profile migration) even though the shared cache still has the file.
  Future<SharedCachedDownload?> resolveEntryDownload(
    Entry entry, {
    String? profileId,
  }) async {
    final remoteName = remoteBaseName(entry.path);
    final remoteExt = fileExtension(entry.path);
    final preferredExtensions =
        remoteExt.isNotEmpty ? <String>[remoteExt] : audioDownloadExtensions;

    // 1. The recorded file still exists.
    if (entry.filePath.trim().isNotEmpty &&
        await _isNonEmptyFile(entry.filePath)) {
      final folder = entry.folderPath.trim().isNotEmpty
          ? entry.folderPath
          : p.dirname(entry.filePath);
      return SharedCachedDownload(folderPath: folder, filePath: entry.filePath);
    }

    // 2. The recorded folder still contains a file (or its archive sibling).
    if (entry.folderPath.trim().isNotEmpty) {
      final inside = await _findFileInDirectory(
        entry.folderPath,
        preferredName: remoteName,
        preferredExtensions: preferredExtensions,
      );
      if (inside.isNotEmpty) {
        return SharedCachedDownload(
          folderPath: entry.folderPath,
          filePath: inside,
        );
      }
      if (remoteName.isNotEmpty) {
        final sibling = p.join(p.dirname(entry.folderPath), remoteName);
        if (await _isNonEmptyFile(sibling)) {
          return SharedCachedDownload(
            folderPath: entry.folderPath,
            filePath: sibling,
          );
        }
      }
    }

    // 3. The canonical shared-cache folder for this entry id.
    try {
      final serverDir = await serverDirectory();
      final canonicalDir =
          p.join(serverDir, downloadFolderName(entry.id, entry.title));
      final inside = await _findFileInDirectory(
        canonicalDir,
        preferredName: remoteName,
        preferredExtensions: preferredExtensions,
      );
      if (inside.isNotEmpty) {
        return SharedCachedDownload(
          folderPath: canonicalDir,
          filePath: inside,
        );
      }
      if (remoteName.isNotEmpty) {
        final sibling = p.join(serverDir, remoteName);
        if (await _isNonEmptyFile(sibling)) {
          return SharedCachedDownload(
            folderPath: canonicalDir,
            filePath: sibling,
          );
        }
      }

      // 4. Legacy per-profile library locations.
      final prefs = await SharedPreferences.getInstance();
      final library = (prefs.getString(libraryPathPreference) ?? '').trim();
      final pid = profileId ?? await currentProfileId();
      if (library.isNotEmpty) {
        final candidates = <String>[
          p.join(library, downloadFolderName(entry.id, entry.title)),
          p.join(library, pid, downloadFolderName(entry.id, entry.title)),
          p.join(p.dirname(library), 'profiles', pid,
              downloadFolderName(entry.id, entry.title)),
        ];
        for (final candidate in candidates) {
          final legacy = await _findFileInDirectory(
            candidate,
            preferredName: remoteName,
            preferredExtensions: preferredExtensions,
          );
          if (legacy.isNotEmpty) {
            return SharedCachedDownload(
              folderPath: candidate,
              filePath: legacy,
            );
          }
        }
        if (remoteName.isNotEmpty) {
          final legacyFile = p.join(library, remoteName);
          if (await _isNonEmptyFile(legacyFile)) {
            return SharedCachedDownload(
              folderPath: p.dirname(legacyFile),
              filePath: legacyFile,
            );
          }
        }
      }
    } catch (e) {
      logger.w('Could not resolve download path for ${entry.id}: $e');
    }
    return null;
  }

  /// Repairs downloaded entries with missing/stale paths using the shared
  /// cache. Returns how many entries were updated.
  Future<int> repairDownloadedEntries(Isar isar, {String? profileId}) async {
    final entries =
        await isar.entrys.where().filter().downloadedEqualTo(true).findAll();
    if (entries.isEmpty) return 0;
    final pid = profileId ?? await currentProfileId();
    final updated = <Entry>[];
    for (final entry in entries) {
      final resolved = await resolveEntryDownload(entry, profileId: pid);
      if (resolved == null) continue;
      if (entry.folderPath != resolved.folderPath ||
          entry.filePath != resolved.filePath) {
        entry.folderPath = resolved.folderPath;
        entry.filePath = resolved.filePath;
        updated.add(entry);
      }
      try {
        await addReference(resolved.folderPath, profileId: pid);
      } catch (e) {
        logger.w('Could not refresh shared download reference: $e');
      }
    }
    if (updated.isNotEmpty) {
      await isar.writeTxn(() => isar.entrys.putAll(updated));
    }
    return updated.length;
  }

  Future<void> _copyDirectory(Directory source, Directory destination) async {
    await destination.create(recursive: true);
    await for (final entity in source.list(recursive: false)) {
      final name = p.basename(entity.path);
      final target = p.join(destination.path, name);
      if (entity is Directory) {
        await _copyDirectory(entity, Directory(target));
      } else if (entity is File) {
        await entity.copy(target);
      }
    }
  }

  Future<void> _moveDirectory(Directory source, String destinationPath) async {
    await Directory(p.dirname(destinationPath)).create(recursive: true);
    try {
      await source.rename(destinationPath);
    } catch (_) {
      final destination = Directory(destinationPath);
      await _copyDirectory(source, destination);
      try {
        await source.delete(recursive: true);
      } catch (e) {
        logger.w('Swallowed error in shared_download_cache.dart: $e');
      }
    }
  }

  /// Moves legacy per-profile downloads into the shared cache and registers the
  /// current profile reference. Safe to call repeatedly; returns updated rows.
  Future<int> migrateProfileDownloads(Isar isar, {String? profileId}) async {
    final entries =
        await isar.entrys.where().filter().downloadedEqualTo(true).findAll();
    final relevant =
        entries.where((entry) => entry.folderPath.trim().isNotEmpty).toList();
    if (relevant.isEmpty) return 0;
    final prefs = await SharedPreferences.getInstance();
    final pid = profileId ??
        (prefs.getString('jellybris.profiles.active') ?? '').trim();
    final effectivePid = pid.isEmpty ? 'default' : pid;
    final serverDir = await serverDirectory();
    final sharedRoot = p.normalize(await rootDirectory());
    var changed = 0;
    final updated = <Entry>[];

    for (final entry in relevant) {
      final canonicalDir =
          p.join(serverDir, downloadFolderName(entry.id, entry.title));
      final oldDirPath = p.normalize(entry.folderPath);
      final paths = _mappedPaths(entry, canonicalDir);
      final newFile = paths['file']!;

      if (oldDirPath != p.normalize(canonicalDir)) {
        final oldDir = Directory(oldDirPath);
        final canonical = Directory(canonicalDir);
        if (!await canonical.exists()) {
          if (await oldDir.exists()) {
            await _moveDirectory(oldDir, canonicalDir);
          }
        } else if (await oldDir.exists()) {
          // The shared cache already has this book (e.g. another profile
          // downloaded it first); drop the duplicate copy.
          final oldInsideShared = p.isWithin(sharedRoot, oldDirPath) ||
              p.equals(sharedRoot, oldDirPath);
          if (!oldInsideShared) {
            try {
              await oldDir.delete(recursive: true);
            } catch (e) {
              logger.w('Swallowed error in shared_download_cache.dart: $e');
            }
          }
        }
        // Remove archive sibling that lived next to the old folder.
        if (entry.filePath.isNotEmpty) {
          final oldFile = File(entry.filePath);
          final oldFileNormalized = p.normalize(entry.filePath);
          if (!p.isWithin(oldDirPath, oldFileNormalized) &&
              oldFileNormalized != p.normalize(newFile)) {
            try {
              if (await oldFile.exists()) await oldFile.delete();
            } catch (e) {
              logger.w('Swallowed error in shared_download_cache.dart: $e');
            }
          }
        }
      }

      await addReference(canonicalDir, profileId: effectivePid);
      if (entry.folderPath != canonicalDir ||
          (newFile.isNotEmpty && entry.filePath != newFile)) {
        entry.folderPath = canonicalDir;
        if (newFile.isNotEmpty) entry.filePath = newFile;
        updated.add(entry);
        changed++;
      }
    }

    if (updated.isNotEmpty) {
      await isar.writeTxn(() => isar.entrys.putAll(updated));
    }
    return changed;
  }

  /// Releases one profile's reference. Physical files are deleted only when
  /// this was the last known reference. If `.refs.json` is missing or corrupt,
  /// shared folders are kept to avoid deleting files still used by another
  /// profile (E10-T6).
  Future<void> release(
    String targetDir, {
    String? profileId,
    List<String> extraFiles = const [],
  }) async {
    if (targetDir.trim().isEmpty) return;
    final normalized = p.normalize(targetDir);
    final pid = profileId ?? await currentProfileId();
    final root = p.normalize(await rootDirectory());
    final insideShared =
        p.isWithin(root, normalized) || p.equals(root, normalized);
    await _withRefsLock(() async {
      final read = await _readRefsDetailed();
      if (read.corrupt) {
        logger.w(
            'Shared download references are corrupt; keeping $normalized to avoid data loss');
        if (!insideShared) {
          await _deletePhysical(normalized, extraFiles);
        }
        return;
      }
      if (!read.exists) {
        if (!insideShared) {
          // Legacy unmanaged path: keep the previous delete behavior.
          await _deletePhysical(normalized, extraFiles);
        } else {
          logger.w(
              'Shared download references are missing; keeping $normalized to avoid deleting files used by other profiles');
        }
        return;
      }
      final refs = read.refs;
      final refsForDir = refs[normalized];
      if (refsForDir == null) {
        if (!insideShared) {
          await _deletePhysical(normalized, extraFiles);
        } else {
          logger
              .w('No reference record for $normalized; keeping shared folder');
        }
        return;
      }
      refsForDir.remove(pid);
      final removedLast = refsForDir.isEmpty;
      if (removedLast) refs.remove(normalized);
      await _writeRefs(refs);
      if (!removedLast) return;
      await _deletePhysical(normalized, extraFiles);
    });
  }

  Future<void> _deletePhysical(
    String normalized,
    List<String> extraFiles,
  ) async {
    try {
      final folder = Directory(normalized);
      if (await folder.exists()) await folder.delete(recursive: true);
    } catch (e) {
      logger.w('Error deleting download folder: $e');
    }
    for (final filePath in extraFiles) {
      if (filePath.trim().isEmpty) continue;
      try {
        final file = File(filePath);
        final insideFolder = p.isWithin(normalized, p.normalize(filePath));
        if (!insideFolder && await file.exists()) await file.delete();
      } catch (e) {
        logger.w('Error deleting download file: $e');
      }
    }
  }
}
