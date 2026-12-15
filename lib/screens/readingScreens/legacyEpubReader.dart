// EPUB reader using the bundled jellybook_epub_view package.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/screens/AudioPicker.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/variables.dart';
import 'package:jellybris/widgets/AudioPlayerWidget.dart';
import 'package:jellybook_epub_view/jellybook_epub_view.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:window_manager/legacy.dart';

class LegacyEpubReader extends StatefulWidget {
  final String title;
  final String comicId;

  const LegacyEpubReader({super.key, required this.title, required this.comicId});

  @override
  State<LegacyEpubReader> createState() => _LegacyEpubReaderState();
}

class _LegacyEpubReaderState extends State<LegacyEpubReader> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  EpubController? _epubController;
  bool _loading = true;
  String? _error;
  String _audioPath = '';

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final isar = Isar.getInstance();
      final entry = await isar?.entrys.where().idEqualTo(widget.comicId).findFirst();
      if (entry == null) throw 'This book is not in the local database.';
      final path = entry.filePath;
      if (path.isEmpty || !await File(path).exists()) {
        throw 'The EPUB file could not be found:\n$path';
      }
      final controller = EpubController(
        document: EpubDocument.openFile(File(path)),
      );
      if (!mounted) {
        controller.dispose();
        return;
      }
      setState(() {
        _epubController = controller;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _epubController?.dispose();
    super.dispose();
  }

  Future<void> _updateChapter(String? epubCfi) async {
    if (epubCfi == null || epubCfi.isEmpty || epubCfi == 'error') return;
    final isar = Isar.getInstance();
    final entry = await isar?.entrys.where().idEqualTo(widget.comicId).findFirst();
    if (entry == null) return;
    await isar!.writeTxn(() async {
      entry.epubCfi = epubCfi;
      // EPUB locations are not page based; mark it as started.
      if (entry.progress < 1) entry.progress = 1;
      await isar.entrys.put(entry);
    });
  }

  Future<void> _goToSavedChapter(EpubController controller) async {
    final isar = Isar.getInstance();
    final entry = await isar?.entrys.where().idEqualTo(widget.comicId).findFirst();
    final cfi = entry?.epubCfi ?? '';
    if (cfi.isNotEmpty) {
      try {
        controller.gotoEpubCfi(cfi);
      } catch (e) {
        logger.w('Could not restore EPUB position: $e');
      }
    }
  }

  Future<void> _toggleFullscreen() async {
    if (!isDesktopPlatform) return;
    final isFull = await windowManager.isFullScreen();
    await windowManager.setFullScreen(!isFull);
  }

  Future<void> _onAudioPickerPressed() async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (context) => AudioPicker()),
    );
    if (result != null && mounted) setState(() => _audioPath = result);
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(loc?.loadingComic ?? 'Opening your book...'),
            ],
          ),
        ),
      );
    }
    if (_error != null || _epubController == null) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, color: Colors.redAccent, size: 56),
                const SizedBox(height: 12),
                Text(_error ?? 'Could not open this EPUB.', textAlign: TextAlign.center),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(loc?.ok ?? 'OK'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Focus(
      autofocus: true,
      child: Scaffold(
        key: _scaffoldKey,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: EpubViewActualChapter(
            controller: _epubController!,
            builder: (chapterValue) => Text(
              chapterValue?.chapter?.Title?.replaceAll('\n', ' ').trim() ??
                  widget.title,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Table of contents',
              icon: const Icon(Icons.toc_rounded),
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
            if (isDesktopPlatform)
              IconButton(
                tooltip: 'Full screen (F11)',
                icon: const Icon(Icons.fullscreen),
                onPressed: _toggleFullscreen,
              ),
            IconButton(
              tooltip: 'Read-along audio',
              icon: Icon(_audioPath.isEmpty ? Icons.audiotrack : Icons.queue_music),
              onPressed: _onAudioPickerPressed,
            ),
            const SizedBox(width: 6),
          ],
        ),
        drawer: Drawer(
          width: 320,
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Text(
                    loc?.tableOfContents ?? 'Table of contents',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: EpubViewTableOfContents(controller: _epubController!),
                ),
              ],
            ),
          ),
        ),
        body: Column(
          children: [
            if (_audioPath.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: AudioPlayerWidget(
                  audioPath: _audioPath,
                  isPlaying: false,
                  progress: 0,
                  onAudioPickerPressed: _onAudioPickerPressed,
                ),
              ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 980),
                  child: EpubView(
                    (url) {
                      logger.d('External link pressed: $url');
                      final uri = Uri.tryParse(url);
                      if (uri != null) {
                        launchUrl(uri, mode: LaunchMode.externalApplication);
                      }
                    },
                    controller: _epubController!,
                    onDocumentLoaded: (document) {
                      logger.d('Document loaded: ${document.Title}');
                      Future.delayed(const Duration(milliseconds: 700), () {
                        if (mounted) _goToSavedChapter(_epubController!);
                      });
                    },
                    onChapterChanged: (chapter) {
                      _updateChapter(_epubController!.generateEpubCfi());
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

