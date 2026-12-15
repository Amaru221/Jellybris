// Deletes a downloaded book from disk and resets its local state.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/variables.dart';
import 'package:path/path.dart' as p;
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shows a confirmation dialog and deletes the download when accepted.
Future<bool> deleteComic(String id, BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) {
      return AlertDialog(
        title: Text(AppLocalizations.of(context)?.delete ?? 'Delete download'),
        content: Text(AppLocalizations.of(context)?.deleteConfirm ??
            'Are you sure you want to delete this downloaded book?'),
        actions: [
          TextButton(
            child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel'),
            onPressed: () => Navigator.of(context).pop(false),
          ),
          FilledButton(
            child: Text(AppLocalizations.of(context)?.delete ?? 'Delete'),
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      );
    },
  );
  if (confirmed != true) return false;
  await confirmedDelete(id);
  return true;
}

Future<void> confirmedDelete(String id) async {
  final isar = Isar.getInstance();
  if (isar == null) return;
  final entry = await isar.entrys.where().idEqualTo(id).findFirst();
  if (entry == null) return;
  final prefs = await SharedPreferences.getInstance();
  final bool useSentry = prefs.getBool('useSentry') ?? false;

  if (entry.downloaded) {
    // Delete the extracted folder.
    try {
      final folder = Directory(entry.folderPath);
      if (entry.folderPath.isNotEmpty && await folder.exists()) {
        await folder.delete(recursive: true);
      }
    } catch (e, s) {
      if (useSentry) await Sentry.captureException(e, stackTrace: s);
      logger.e('Error deleting directory: $e');
    }
    // For PDF/EPUB/audio the file lives inside folderPath, but for archives
    // the original download path may sit next to it. Clean it up as well.
    try {
      if (entry.filePath.isNotEmpty) {
        final file = File(entry.filePath);
        final insideFolder = entry.folderPath.isNotEmpty &&
            p.isWithin(p.normalize(entry.folderPath), p.normalize(entry.filePath));
        if (!insideFolder && await file.exists()) {
          await file.delete();
        }
      }
    } catch (e, s) {
      if (useSentry) await Sentry.captureException(e, stackTrace: s);
      logger.e('Error deleting file: $e');
    }

    entry.downloaded = false;
    entry.folderPath = '';
    entry.filePath = '';
    entry.pageNum = 0;
    entry.progress = 0;
    entry.epubCfi = '';
    await isar.writeTxn(() async {
      await isar.entrys.put(entry);
    });
    logger.i('Deleted download: ${entry.title}');
  }
}
