// File preparation and integrity checks shared by the download queue.
//
// Once a download finishes, the temporary file is moved into the local
// library: archives are unpacked, PDF/EPUB/audio files are moved into place
// and metadata (ComicInfo.xml, EPUB) is read.

import 'dart:io';

import 'package:isar/isar.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/providers/ComicInfoXML.dart';
import 'package:jellybris/providers/parseEpub.dart';
import 'package:jellybris/services/archive_extractor.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/variables.dart';
import 'package:path/path.dart' as p;

const List<String> archiveDownloadExtensions = ['zip', 'cbz', 'rar', 'cbr'];
const List<String> audioDownloadExtensions = [
  'flac',
  'mpga',
  'mp3',
  'm3u',
  'm3u8',
  'm4a',
  'm4b',
  'wav',
];

bool isSupportedDownloadExtension(String extension) {
  final ext = extension.toLowerCase();
  return archiveDownloadExtensions.contains(ext) ||
      ext == 'pdf' ||
      ext == 'epub' ||
      audioDownloadExtensions.contains(ext);
}

/// Result of moving a completed temporary download into the local library.
class PreparedDownload {
  final String folderPath;
  final String filePath;
  final bool isArchive;

  const PreparedDownload({
    required this.folderPath,
    required this.filePath,
    required this.isArchive,
  });
}

/// Computes the canonical folder name for a book in the shared cache. It
/// depends only on the stable Jellyfin item id so every profile maps the same
/// book to the same folder regardless of per-profile title edits.
String downloadFolderName(String entryId, String title) {
  final safeId = entryId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
  if (safeId.isNotEmpty) return safeId;
  return sanitizeFileName(title, fallback: 'book');
}

/// Integrity verification performed when a download stream completes.
class DownloadIntegrityException implements Exception {
  final String message;
  const DownloadIntegrityException(this.message);
  @override
  String toString() => message;
}

/// Validates the downloaded temporary file before preparing it.
Future<void> verifyDownloadedFile({
  required File file,
  int? expectedBytes,
  String? extension,
}) async {
  if (!await file.exists()) {
    throw const DownloadIntegrityException(
        'The downloaded file is missing after transfer.');
  }
  final size = await file.length();
  if (size <= 0) {
    throw const DownloadIntegrityException(
        'The downloaded file is empty (0 bytes).');
  }
  if (expectedBytes != null && expectedBytes > 0 && size != expectedBytes) {
    throw DownloadIntegrityException(
        'Incomplete download: expected $expectedBytes bytes but got $size.');
  }
  // ZIP-based containers have a recognizable signature (PK\x03\x04, or an
  // empty/spanned archive). Reject obvious garbage before extraction.
  final ext = (extension ?? '').toLowerCase();
  if (ext == 'zip' || ext == 'cbz') {
    final raf = await file.open();
    try {
      final header = await raf.read(4);
      final ok = header.length >= 2 && header[0] == 0x50 && header[1] == 0x4B;
      if (!ok) {
        throw const DownloadIntegrityException(
            'The downloaded archive is not a valid ZIP/CBZ file.');
      }
    } finally {
      await raf.close();
    }
  }
  // RAR4/RAR5 signature: "Rar!\x1A\x07".
  if (ext == 'rar' || ext == 'cbr') {
    final raf = await file.open();
    try {
      final header = await raf.read(4);
      final ok = header.length >= 4 &&
          header[0] == 0x52 &&
          header[1] == 0x61 &&
          header[2] == 0x72 &&
          header[3] == 0x21;
      if (!ok) {
        throw const DownloadIntegrityException(
            'The downloaded archive is not a valid RAR/CBR file.');
      }
    } finally {
      await raf.close();
    }
  }
}

/// Moves/expands a completed download into the library folder.
Future<PreparedDownload> prepareDownloadedFile({
  required File downloadedFile,
  required String fileName,
  required String extension,
  required String targetDir,
  Entry? entry,
  Isar? isar,
}) async {
  final target = Directory(targetDir);
  if (await target.exists()) await target.delete(recursive: true);
  await target.create(recursive: true);
  final ext = extension.toLowerCase();

  if (archiveDownloadExtensions.contains(ext)) {
    try {
      if (ext == 'zip' || ext == 'cbz') {
        await ArchiveExtractor.extractZip(downloadedFile.path, targetDir);
      } else {
        await ArchiveExtractor.extractRar(downloadedFile.path, targetDir);
      }
    } finally {
      try {
        if (await downloadedFile.exists()) await downloadedFile.delete();
      } catch (e) { logger.w('Swallowed error in download_preparer.dart: $e'); }
    }
    final archivePath = p.join(p.dirname(targetDir), fileName);
    entry?.folderPath = targetDir;
    entry?.filePath = archivePath;
    if (entry != null) {
      try {
        await parseXML(entry, isarOverride: isar);
      } catch (e) {
        logger.w('ComicInfo.xml not processed: $e');
      }
    }
    return PreparedDownload(
      folderPath: targetDir,
      filePath: archivePath,
      isArchive: true,
    );
  }

  if (ext == 'pdf' || ext == 'epub' || audioDownloadExtensions.contains(ext)) {
    final finalFile = File(p.join(targetDir, fileName));
    try {
      await downloadedFile.rename(finalFile.path);
    } on FileSystemException {
      await downloadedFile.copy(finalFile.path);
      await downloadedFile.delete();
    }
    entry?.folderPath = targetDir;
    entry?.filePath = finalFile.path;
    if (entry != null && ext == 'epub') {
      try {
        await parseEpub(entry, isarOverride: isar);
      } catch (e) {
        logger.w('EPUB metadata could not be read: $e');
      }
    }
    return PreparedDownload(
      folderPath: targetDir,
      filePath: finalFile.path,
      isArchive: false,
    );
  }

  try {
    if (await downloadedFile.exists()) await downloadedFile.delete();
  } catch (e) { logger.w('Swallowed error in download_preparer.dart: $e'); }
  try {
    if (await target.exists()) await target.delete(recursive: true);
  } catch (e) { logger.w('Swallowed error in download_preparer.dart: $e'); }
  throw ArchiveExtractionException(
      'The file type ".$ext" is not supported by Jellybris.');
}
