// Routes a downloaded entry to the correct reader (PDF, comic, EPUB, audio).

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/l10n.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/screens/readingScreens/audiobookReader.dart';
import 'package:jellybris/screens/readingScreens/cbrCbzReader.dart';
import 'package:jellybris/screens/readingScreens/epubReader.dart';
import 'package:jellybris/screens/readingScreens/pdfReader.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/services/shared_download_cache.dart';
import 'package:jellybris/variables.dart';

class ReadingScreen extends StatefulWidget {
  final String title;
  final String comicId;
  final int? initialPage;
  final String? initialCfi;

  /// Opens audiobooks using Jellyfin streaming instead of a local file when
  /// possible. Non-downloaded audiobooks always stream.
  final bool preferStreaming;

  const ReadingScreen({
    super.key,
    required this.title,
    required this.comicId,
    this.initialPage,
    this.initialCfi,
    this.preferStreaming = false,
  });

  @override
  State<ReadingScreen> createState() => _ReadingScreenState();
}

class _ReadingScreenState extends State<ReadingScreen> {
  static const _comicExtensions = {'cbz', 'cbr', 'zip', 'rar'};
  static const _audioExtensions = {
    'flac',
    'mpga',
    'mp3',
    'm3u',
    'm3u8',
    'm4a',
    'm4b',
    'wav',
  };

  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  String _detectExtension(Entry entry) {
    final known = {
      'pdf',
      'epub',
      ..._comicExtensions,
      ..._audioExtensions,
    };
    final remoteExt = fileExtension(entry.path);
    if (known.contains(remoteExt)) return remoteExt;
    final fileExt = fileExtension(entry.filePath);
    if (known.contains(fileExt)) return fileExt;

    // Fall back to inspecting the extracted folder.
    try {
      final folder = Directory(entry.folderPath);
      if (folder.existsSync()) {
        final files = folder
            .listSync(recursive: true)
            .whereType<File>()
            .map((f) => fileExtension(f.path))
            .toList();
        for (final ext in ['pdf', 'epub', ..._audioExtensions]) {
          if (files.contains(ext)) return ext;
        }
        const imageExts = {'jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp'};
        if (files.any(imageExts.contains)) return 'cbz';
      }
    } catch (e) {
      logger.w('Could not inspect downloaded folder: $e');
    }
    return '';
  }

  Future<void> _open() async {
    if (_started) return;
    _started = true;
    final isar = Isar.getInstance();
    final entry =
        await isar?.entrys.where().idEqualTo(widget.comicId).findFirst();
    if (!mounted) return;

    if (entry == null) {
      _showError(
        AppLocalizations.of(context)?.unknownError ??
            'An unknown error has occurred.',
      );
      return;
    }

    // Pull synced progress before opening the reader so another device's
    // position can be resumed. Network/plugin errors keep local progress.
    try {
      await ReadingSyncController.instance
          .onBookOpened(itemId: widget.comicId)
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      // Degraded/offline: continue with local Entry progress.
    }
    // Repair legacy entries whose filePath/folderPath were lost while the
    // actual downloaded file is still present in the shared cache.
    if (entry.downloaded &&
        (entry.filePath.isEmpty || !File(entry.filePath).existsSync())) {
      try {
        final resolved =
            await SharedDownloadCache.instance.resolveEntryDownload(entry);
        if (resolved != null) {
          entry.folderPath = resolved.folderPath;
          entry.filePath = resolved.filePath;
          await isar?.writeTxn(() async {
            await isar.entrys.put(entry);
          });
          await SharedDownloadCache.instance
              .addReference(resolved.folderPath);
        }
      } catch (e) {
        logger.w('Could not repair download path for ${entry.id}: $e');
      }
    }
    if (!mounted) return;

    final ext = _detectExtension(entry);
    final isAudio =
        entry.type == EntryType.audiobook || _audioExtensions.contains(ext);
    if (!entry.downloaded && !isAudio) {
      _showError(
        AppLocalizations.of(context)?.downloadExplanation ??
            'Jellybris needs to download the comic before you can read it',
      );
      return;
    }

    logger.i('Opening "${entry.title}" with extension "$ext"');
    Widget? reader;
    if (ext == 'pdf') {
      reader = PdfReader(
        comicId: widget.comicId,
        title: widget.title,
        initialPage: widget.initialPage,
      );
    } else if (_comicExtensions.contains(ext)) {
      reader = CbrCbzReader(
        comicId: widget.comicId,
        title: widget.title,
        initialPage: widget.initialPage,
      );
    } else if (ext == 'epub') {
      reader = EpubReader(
        comicId: widget.comicId,
        title: widget.title,
        initialCfi: widget.initialCfi,
      );
    } else if (isAudio) {
      reader = AudioBookReader(
        audioBookId: widget.comicId,
        title: widget.title,
        preferStreaming: widget.preferStreaming || !entry.downloaded,
      );
    }

    if (reader == null) {
      _showError(
        '${AppLocalizations.of(context)?.unsupportedFileType ?? 'File Type Not Supported'}: '
        '${ext.isEmpty ? entry.path.split(RegExp(r'[\\/]')).last : ext}',
      );
      return;
    }

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (context, animation, secondaryAnimation) => reader!,
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  void _showError(String message) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context)?.error ?? 'Error'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              if (Navigator.of(context).canPop()) Navigator.of(context).pop();
            },
            child: Text(AppLocalizations.of(context)?.ok ?? 'OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(AppLocalizations.of(context)?.loadingComic ??
                'Opening your book...'),
          ],
        ),
      ),
    );
  }
}
