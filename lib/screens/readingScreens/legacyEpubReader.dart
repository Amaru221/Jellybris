// EPUB reader using the vendored jellybook_epub_view package. Used on Linux
// (D-10) and as fallback when the WebView/Epub.js reader is unavailable.
//
// Local annotations (bookmarks, notes and selected-text highlights) are
// persisted through BookAnnotationRepository so they work offline and are
// shared with the other readers.

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SelectedContent;
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/screens/AudioPicker.dart';
import 'package:jellybris/services/book_annotation_repository.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/utils/epub_text_fix.dart';
import 'package:jellybris/variables.dart';
import 'package:jellybris/widgets/AudioPlayerWidget.dart';
import 'package:jellybris/widgets/annotation_editor_dialog.dart';
import 'package:jellybook_epub_view/jellybook_epub_view.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
  String _userId = '';
  String _currentCfi = '';
  String _chapterLabel = '';
  String? _selectedText;
  bool _annotationDialogOpen = false;
  BookAnnotationRepository? _repository;
  List<BookAnnotation> _annotations = [];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final isar = Isar.getInstance();
      if (isar == null) throw 'The local database is not available.';
      final entry = await isar.entrys.where().idEqualTo(widget.comicId).findFirst();
      if (entry == null) throw 'This book is not in the local database.';
      final path = entry.filePath;
      if (path.isEmpty || !await File(path).exists()) {
        throw 'The EPUB file could not be found:\n$path';
      }
      var userId = '';
      try {
        final prefs = await SharedPreferences.getInstance();
        userId = prefs.getString('UserId') ?? '';
      } catch (e) {
        logger.w('Could not read preferences in legacy EPUB reader: $e');
      }
      final repository = BookAnnotationRepository(isar);
      final annotations = await repository.listForBook(
        itemId: widget.comicId,
        userId: userId,
        formats: const {'epub'},
      );
      final controller = EpubController(
        document: EpubDocument.openFile(File(path)),
      );
      if (!mounted) {
        controller.dispose();
        return;
      }
      setState(() {
        _epubController = controller;
        _repository = repository;
        _userId = userId;
        _annotations = annotations;
        _chapterLabel = widget.title;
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

  // ---------------------------------------------------------------------------
  // Annotations
  // ---------------------------------------------------------------------------

  String _newAnnotationId() {
    final random = math.Random.secure().nextInt(0x7fffffff);
    return 'ann-${DateTime.now().microsecondsSinceEpoch.toRadixString(16)}-'
        '${random.toRadixString(16)}';
  }

  String _kindLabel(BookAnnotation annotation) {
    switch (annotation.kind) {
      case AnnotationKind.bookmark:
        return 'Marcador';
      case AnnotationKind.note:
        return annotation.rects.isNotEmpty ? 'Nota en zona' : 'Nota';
      case AnnotationKind.highlight:
        return 'Subrayado';
    }
  }

  IconData _kindIcon(BookAnnotation annotation) {
    switch (annotation.kind) {
      case AnnotationKind.bookmark:
        return Icons.bookmark;
      case AnnotationKind.note:
        return Icons.sticky_note_2_outlined;
      case AnnotationKind.highlight:
        return Icons.border_color;
    }
  }

  Future<void> _saveAnnotation(BookAnnotation annotation) async {
    final repository = _repository;
    if (repository == null) return;
    await repository.save(annotation);
    if (!mounted) return;
    setState(() {
      final index = _annotations.indexWhere((a) => a.id == annotation.id);
      if (index >= 0) {
        _annotations[index] = annotation;
      } else {
        _annotations.add(annotation);
      }
    });
  }

  Future<void> _deleteAnnotation(BookAnnotation annotation) async {
    final repository = _repository;
    if (repository != null) {
      await repository.softDelete(annotation.id);
    }
    if (!mounted) return;
    setState(() => _annotations.removeWhere((a) => a.id == annotation.id));
  }

  Future<void> _toggleBookmark() async {
    if (_currentCfi.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Espera a que cargue el capítulo.')),
      );
      return;
    }
    final existing = _annotations
        .where((a) =>
            a.kind == AnnotationKind.bookmark && a.cfiStart == _currentCfi)
        .toList();
    if (existing.isNotEmpty) {
      for (final annotation in existing) {
        await _deleteAnnotation(annotation);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Marcador eliminado')),
        );
      }
      return;
    }
    final now = DateTime.now().toUtc();
    await _saveAnnotation(BookAnnotation(
      id: _newAnnotationId(),
      itemId: widget.comicId,
      userId: _userId,
      kind: AnnotationKind.bookmark,
      format: 'epub',
      cfiStart: _currentCfi,
      selectedText: _chapterLabel,
      color: 0xFFFFC107,
      createdAt: now,
      updatedAt: now,
      dirty: true,
    ));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Marcador añadido')),
      );
    }
  }

  Future<void> _addNote() async {
    if (_annotationDialogOpen) return;
    _annotationDialogOpen = true;
    final draft = await showAnnotationEditorDialog(
      context,
      title: 'Nueva nota',
      showColors: false,
      requireNote: true,
      previewText: _selectedText ?? _chapterLabel,
    );
    _annotationDialogOpen = false;
    if (draft == null || !mounted) return;
    final now = DateTime.now().toUtc();
    await _saveAnnotation(BookAnnotation(
      id: _newAnnotationId(),
      itemId: widget.comicId,
      userId: _userId,
      kind: AnnotationKind.note,
      format: 'epub',
      cfiStart: _currentCfi,
      selectedText: _selectedText ?? _chapterLabel,
      note: draft.note,
      color: kAnnotationColors.first,
      createdAt: now,
      updatedAt: now,
      dirty: true,
    ));
    if (mounted) setState(() => _selectedText = null);
  }

  Future<void> _saveSelection({int? color, bool withNote = false}) async {
    final selectedText = _selectedText;
    if (selectedText == null || selectedText.isEmpty) return;
    var selectedColor = color ?? kAnnotationColors.first;
    var note = '';
    if (withNote) {
      if (_annotationDialogOpen) return;
      _annotationDialogOpen = true;
      final draft = await showAnnotationEditorDialog(
        context,
        title: 'Nueva anotación',
        initialColor: selectedColor,
        previewText: selectedText,
      );
      _annotationDialogOpen = false;
      if (draft == null) return;
      selectedColor = draft.color;
      note = draft.note;
    }
    if (!mounted) return;
    final now = DateTime.now().toUtc();
    await _saveAnnotation(BookAnnotation(
      id: _newAnnotationId(),
      itemId: widget.comicId,
      userId: _userId,
      kind: note.isEmpty ? AnnotationKind.highlight : AnnotationKind.note,
      format: 'epub',
      cfiStart: _currentCfi,
      selectedText: selectedText,
      note: note,
      color: selectedColor,
      createdAt: now,
      updatedAt: now,
      dirty: true,
    ));
    if (mounted) setState(() => _selectedText = null);
  }

  Future<void> _editAnnotation(BookAnnotation annotation) async {
    if (_annotationDialogOpen) return;
    _annotationDialogOpen = true;
    final draft = await showAnnotationEditorDialog(
      context,
      title: 'Editar anotación',
      initialColor: annotation.color,
      initialNote: annotation.note,
      showColors: annotation.kind != AnnotationKind.bookmark,
      requireNote:
          annotation.kind == AnnotationKind.note && annotation.rects.isEmpty,
      previewText: annotation.selectedText,
    );
    _annotationDialogOpen = false;
    if (draft == null || !mounted) return;
    annotation
      ..color = draft.color
      ..note = draft.note;
    if (annotation.kind != AnnotationKind.bookmark) {
      annotation.kind =
          draft.note.isEmpty ? AnnotationKind.highlight : AnnotationKind.note;
    }
    await _saveAnnotation(annotation);
  }

  void _onSelectionChanged(SelectedContent? content) {
    final text = stripWordJoiners(content?.plainText ?? '').trim();
    if (text.isEmpty) {
      if (_selectedText != null && mounted) {
        setState(() => _selectedText = null);
      }
      return;
    }
    if (text != _selectedText && mounted) {
      setState(() => _selectedText = text);
    }
  }

  void _jumpToAnnotation(BookAnnotation annotation) {
    Navigator.of(context).pop();
    if (annotation.cfiStart.isEmpty) return;
    try {
      _epubController?.gotoEpubCfi(annotation.cfiStart);
    } catch (e) {
      logger.w('Could not jump to EPUB annotation: $e');
    }
  }

  Widget _buildSelectionBar(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(28),
      color: theme.colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final color in kAnnotationColors)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Tooltip(
                  message: 'Resaltar',
                  child: InkWell(
                    key: Key('legacyEpubColor-$color'),
                    customBorder: const CircleBorder(),
                    onTap: () => _saveSelection(color: color),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Color(color),
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: theme.colorScheme.outlineVariant),
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(width: 4),
            TextButton.icon(
              key: const Key('legacyEpubAddNoteButton'),
              onPressed: () => _saveSelection(withNote: true),
              icon: const Icon(Icons.edit_note, size: 18),
              label: const Text('Nota'),
            ),
            IconButton(
              key: const Key('legacyEpubClearSelectionButton'),
              tooltip: 'Cancelar selección',
              icon: const Icon(Icons.close),
              onPressed: () => setState(() => _selectedText = null),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnnotationsDrawer(BuildContext context) {
    final theme = Theme.of(context);
    final sorted = [..._annotations]..sort((a, b) {
        final pageCompare = a.page.compareTo(b.page);
        if (pageCompare != 0) return pageCompare;
        return a.createdAt.compareTo(b.createdAt);
      });
    return Drawer(
      width: 360,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  Icon(Icons.bookmarks_outlined,
                      color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Anotaciones (${sorted.length})',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: sorted.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Sin anotaciones todavía.\nSelecciona texto o usa el marcador de la barra superior.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.separated(
                      itemCount: sorted.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final annotation = sorted[index];
                        final subtitle = annotation.note.isNotEmpty
                            ? annotation.note
                            : annotation.selectedText;
                        return ListTile(
                          leading: Icon(
                            _kindIcon(annotation),
                            color: Color(annotation.color),
                          ),
                          title: Text(
                            _kindLabel(annotation),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: subtitle.isNotEmpty
                              ? Text(
                                  subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                )
                              : null,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Editar',
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => _editAnnotation(annotation),
                              ),
                              IconButton(
                                tooltip: 'Eliminar',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _deleteAnnotation(annotation),
                              ),
                            ],
                          ),
                          onTap: () => _jumpToAnnotation(annotation),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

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

    final bookmark = _annotations
        .where((a) =>
            a.kind == AnnotationKind.bookmark &&
            _currentCfi.isNotEmpty &&
            a.cfiStart == _currentCfi)
        .toList();

    return Focus(
      autofocus: true,
      child: Scaffold(
        key: _scaffoldKey,
        endDrawer: _buildAnnotationsDrawer(context),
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
              tooltip: bookmark.isEmpty ? 'Añadir marcador' : 'Quitar marcador',
              icon: Icon(
                bookmark.isEmpty ? Icons.bookmark_border : Icons.bookmark,
                color: bookmark.isEmpty ? null : Colors.amber,
              ),
              onPressed: _toggleBookmark,
            ),
            IconButton(
              tooltip: 'Añadir nota',
              icon: const Icon(Icons.sticky_note_2_outlined),
              onPressed: _addNote,
            ),
            IconButton(
              tooltip: 'Anotaciones (${_annotations.length})',
              icon: const Icon(Icons.bookmarks_outlined),
              onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
            ),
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
        body: Stack(
          children: [
            Column(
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
                      child: SelectionArea(
                        onSelectionChanged: _onSelectionChanged,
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
                            final cfi = _epubController!.generateEpubCfi();
                            if (cfi != null && cfi.isNotEmpty && cfi != 'error') {
                              _currentCfi = cfi;
                              _updateChapter(cfi);
                            }
                            final label = chapter?.chapter?.Title
                                    ?.replaceAll('\n', ' ')
                                    .trim() ??
                                '';
                            if (mounted) {
                              setState(() {
                                if (label.isNotEmpty) _chapterLabel = label;
                              });
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_selectedText != null)
              Positioned(
                left: 12,
                right: 12,
                bottom: 16,
                child: Center(child: _buildSelectionBar(context)),
              ),
          ],
        ),
      ),
    );
  }
}
