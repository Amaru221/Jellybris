// Validation helpers for update packages (E10-T2).
//
// Update archives must not contain absolute paths, drive letters or `..`
// segments (zip-slip), and checksums are mandatory before extraction.

import 'dart:io';

import 'package:archive/archive.dart';

import 'package:jellybris/services/update_service.dart';

/// Returns true when [rawEntryPath] stays inside the extraction directory.
bool isSafeArchiveEntryPath(String rawEntryPath) {
  if (rawEntryPath.isEmpty || rawEntryPath.contains('\u0000')) return false;
  final normalized = rawEntryPath.replaceAll('\\', '/');
  if (normalized.startsWith('/')) return false;
  if (RegExp(r'^[A-Za-z]:').hasMatch(normalized)) return false;
  final segments = normalized
      .split('/')
      .where((segment) => segment.isNotEmpty && segment != '.')
      .toList(growable: false);
  if (segments.any((segment) => segment == '..')) return false;
  return true;
}

/// Decodes [archive] as ZIP and rejects it if any entry would escape the
/// extraction directory.
Future<void> validateZipArchiveForUpdate(File archive) async {
  List<int> bytes;
  try {
    bytes = await archive.readAsBytes();
  } on FileSystemException catch (e) {
    throw UpdateException('Could not read the update package: ${e.message}');
  }
  Archive decoded;
  try {
    decoded = ZipDecoder().decodeBytes(bytes);
  } catch (e) {
    throw const UpdateException('The update package is not a valid ZIP file.');
  }
  for (final entry in decoded.files) {
    if (!isSafeArchiveEntryPath(entry.name)) {
      throw UpdateException(
          'The update package contains an unsafe path: ${entry.name}');
    }
  }
}

/// Validates the listing of a `.tar.gz` archive using the system `tar`.
Future<void> validateTarGzArchiveForUpdate(File archive) async {
  final listing = await Process.run(
    'tar',
    ['-tzf', archive.path],
    runInShell: false,
  );
  if (listing.exitCode != 0) {
    throw UpdateException(
        'Could not inspect the update package: ${listing.stderr}');
  }
  final lines = (listing.stdout as String).split(RegExp(r'\r?\n'));
  for (final line in lines) {
    final entry = line.trim();
    if (entry.isEmpty) continue;
    if (!isSafeArchiveEntryPath(entry)) {
      throw UpdateException(
          'The update package contains an unsafe path: $entry');
    }
  }
}
