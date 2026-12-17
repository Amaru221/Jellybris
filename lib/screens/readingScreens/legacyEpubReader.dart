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
import 'package:flutter/services.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/screens/AudioPicker.dart';
import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/services/book_annotation_repository.dart';
import 'package:jellybris/services/reader_settings_controller.dart';
import 'package:jellybris/services/reading_lookup_service.dart';
import 'package:jellybris/services/reading_session_tracker.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/utils/annotation_id.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/utils/epub_font_options.dart';
import 'package:jellybris/utils/epub_reader_colors.dart';
import 'package:jellybris/utils/epub_text_fix.dart';
import 'package:jellybris/utils/reading_progress.dart';
import 'package:jellybris/variables.dart';
import 'package:jellybris/widgets/AudioPlayerWidget.dart';
import 'package:jellybris/widgets/annotation_editor_dialog.dart';
import 'package:jellybris/widgets/annotation_sync_banner.dart';
import 'package:jellybris/widgets/annotations_panel.dart';
import 'package:jellybris/widgets/lookup_dialog.dart';
import 'package:jellybris/widgets/epub_font_menu_button.dart';
import 'package:jellybris/widgets/epub_reading_colors_dialog.dart';
import 'package:jellybris/widgets/reader_progress_bar.dart';
import 'package:jellybris/widgets/shortcuts_help_dialog.dart';
import 'package:jellybook_epub_view/jellybook_epub_view.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:window_manager/legacy.dart';

class LegacyEpubReader extends StatefulWidget {
  final String title;
  final String comicId;
  final String? initialCfi;

  const LegacyEpubReader({
    super.key,
    required this.title,
    required this.comicId,
    this.initialCfi,
  });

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
  bool _showAnnotationsPanel = false;
  EpubFontOption _fontOption = epubFontOptions.first;
  EpubReaderColors _readerColors = const EpubReaderColors.followApp();
  double _progress = 0;
  String? _lastJumpedAnnotationId;
  BookAnnotationRepository? _repository;
  List<BookAnnotation> _annotations = [];
  int _lastAnnotationSyncGeneration = 0;

  @override
  void initState() {
    super.initState();
    _lastAnnotationSyncGeneration =
        AnnotationSyncController.instance.syncGeneration;
    AnnotationSyncController.instance.addListener(_onAnnotationSyncChanged);
    unawaited(
        ReadingSessionTracker.instance.startSession(itemId: widget.comicId));
    _init();
  }

  void _onAnnotationSyncChanged() {
    final controller = AnnotationSyncController.instance;
    if (!mounted ||
        controller.syncGeneration == _lastAnnotationSyncGeneration) {
      return;
    }
    _lastAnnotationSyncGeneration = controller.syncGeneration;
    unawaited(_reloadAnnotationsFromLocal());
  }

  Future<void> _reloadAnnotationsFromLocal() async {
    final repository = _repository;
    if (repository == null) return;
    final annotations = await repository.listForBook(
      itemId: widget.comicId,
      userId: _userId,
      formats: const {'epub'},
    );
    if (!mounted) return;
    setState(() => _annotations = annotations);
  }

  Future<void> _syncAnnotationsOnOpen() async {
    final controller = AnnotationSyncController.instance;
    await controller.onBookOpened(itemId: widget.comicId);
    if (!mounted) return;
    _lastAnnotationSyncGeneration = controller.syncGeneration;
    maybeShowAnnotationSyncSnackBar(context, controller);
  }

  void _notifyAnnotationLocalChange() {
    unawaited(AnnotationSyncController.instance
        .onLocalChange(itemId: widget.comicId));
  }

  Future<void> _init() async {
    try {
      final isar = Isar.getInstance();
      if (isar == null) throw 'The local database is not available.';
      final entry =
          await isar.entrys.where().idEqualTo(widget.comicId).findFirst();
      if (entry == null) throw 'This book is not in the local database.';
      final path = entry.filePath;
      if (path.isEmpty || !await File(path).exists()) {
        throw 'The EPUB file could not be found:\n$path';
      }
      var userId = '';
      var fontOption = epubFontOptions.first;
      var readerColors = const EpubReaderColors.followApp();
      try {
        final prefs = await SharedPreferences.getInstance();
        userId = prefs.getString('UserId') ?? '';
        final readerSettings = await ReaderSettingsController.instance
            .resolveSettingsForBook(prefs, widget.comicId);
        fontOption = epubFontOptionById(readerSettings.epubFontFamily);
        readerColors = readerSettings.readerColors;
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
        _fontOption = fontOption;
        _readerColors = readerColors;
        _annotations = annotations;
        _chapterLabel = widget.title;
        _loading = false;
      });
      unawaited(_syncAnnotationsOnOpen());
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
    AnnotationSyncController.instance.removeListener(_onAnnotationSyncChanged);
    unawaited(ReadingSessionTracker.instance.endSession());
    _epubController?.dispose();
    super.dispose();
  }

  Future<void> _updateChapter(String? epubCfi,
      {double? progressPercent}) async {
    if (epubCfi == null || epubCfi.isEmpty || epubCfi == 'error') return;
    final isar = Isar.getInstance();
    final entry =
        await isar?.entrys.where().idEqualTo(widget.comicId).findFirst();
    if (entry == null) return;
    await isar!.writeTxn(() async {
      entry.epubCfi = epubCfi;
      if (progressPercent != null && progressPercent.isFinite) {
        entry.progress = progressPercent.clamp(0.0, 100.0).toDouble();
      }
      await isar.entrys.put(entry);
    });
    unawaited(ReadingSyncController.instance.onProgressChanged(
      itemId: widget.comicId,
      percentage: entry.progress,
      position: entry.epubCfi,
      isFinished: entry.progress >= 100,
    ));
  }

  Future<void> _goToSavedChapter(EpubController controller) async {
    final isar = Isar.getInstance();
    final entry =
        await isar?.entrys.where().idEqualTo(widget.comicId).findFirst();
    final cfi = (widget.initialCfi?.trim().isNotEmpty ?? false)
        ? widget.initialCfi!.trim()
        : (entry?.epubCfi ?? '');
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

  Future<void> _setFontOption(EpubFontOption option) async {
    if (option.id == _fontOption.id) return;
    setState(() => _fontOption = option);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(epubFontPreference, option.id);
      await ReaderSettingsController.instance.markLocalSettingsChanged(prefs);
    } catch (e) {
      logger.w('Could not persist EPUB font: $e');
    }
  }

  Future<void> _setReaderColors(EpubReaderColors colors) async {
    setState(() => _readerColors = colors);
    try {
      final prefs = await SharedPreferences.getInstance();
      await saveEpubReaderColors(prefs, colors);
      await ReaderSettingsController.instance.markLocalSettingsChanged(prefs);
    } catch (e) {
      logger.w('Could not persist EPUB colors: $e');
    }
  }

  Future<void> _onAudioPickerPressed() async {
    final result = await showAudioPicker(context);
    if (result != null && mounted) setState(() => _audioPath = result);
  }

  // ---------------------------------------------------------------------------
  // Annotations
  // ---------------------------------------------------------------------------

  String _newAnnotationId() => newAnnotationId();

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
    _notifyAnnotationLocalChange();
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
      _notifyAnnotationLocalChange();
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
    _lastJumpedAnnotationId = annotation.id;
    if (annotation.cfiStart.isEmpty) return;
    try {
      _epubController?.gotoEpubCfi(annotation.cfiStart);
    } catch (e) {
      logger.w('Could not jump to EPUB annotation: $e');
    }
  }

  void _jumpAnnotation(int direction) {
    if (_annotations.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay anotaciones en este libro')),
      );
      return;
    }
    final sorted = [..._annotations]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final currentIndex = _lastJumpedAnnotationId == null
        ? -1
        : sorted.indexWhere((a) => a.id == _lastJumpedAnnotationId);
    final nextIndex = currentIndex < 0
        ? (direction > 0 ? 0 : sorted.length - 1)
        : (currentIndex + direction) % sorted.length;
    final annotation = sorted[nextIndex];
    _jumpToAnnotation(annotation);
    final label = annotation.note.isNotEmpty ? annotation.note : '';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Anotación ${nextIndex + 1}/${sorted.length}${label.isEmpty ? '' : ': $label'}',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _showShortcutsHelp() {
    return showKeyboardShortcutsDialog(
      context,
      title: 'Atajos de teclado · EPUB',
      entries: const [
        ShortcutHelpEntry(keys: 'F11', action: 'Pantalla completa'),
        ShortcutHelpEntry(keys: 'B', action: 'Añadir / quitar marcador'),
        ShortcutHelpEntry(
            keys: 'N', action: 'Añadir nota en la posición actual'),
        ShortcutHelpEntry(
            keys: '[ / ]', action: 'Anotación anterior / siguiente'),
        ShortcutHelpEntry(keys: 'Escape', action: 'Cerrar panel o selección'),
        ShortcutHelpEntry(keys: '? / F1', action: 'Mostrar esta ayuda'),
      ],
    );
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.f1 ||
        (key == LogicalKeyboardKey.slash &&
            HardwareKeyboard.instance.isShiftPressed)) {
      _showShortcutsHelp();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyB) {
      unawaited(_toggleBookmark());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyN) {
      unawaited(_addNote());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.bracketLeft) {
      _jumpAnnotation(-1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.bracketRight) {
      _jumpAnnotation(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      if (_showAnnotationsPanel && isWideAnnotationsLayout(context)) {
        setState(() => _showAnnotationsPanel = false);
      } else if (_selectedText != null) {
        setState(() => _selectedText = null);
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.f11) {
      _toggleFullscreen();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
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
                        border:
                            Border.all(color: theme.colorScheme.outlineVariant),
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
            PopupMenuButton<String>(
              key: const Key('legacyEpubSelectionMoreButton'),
              tooltip: 'Más opciones',
              icon: const Icon(Icons.more_vert),
              onSelected: (action) {
                switch (action) {
                  case 'copy':
                    final text = _selectedText;
                    if (text != null) {
                      unawaited(Clipboard.setData(ClipboardData(text: text)));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Texto copiado al portapapeles')),
                      );
                    }
                    break;
                  case 'note':
                    unawaited(_saveSelection(withNote: true));
                    break;
                  case 'define':
                  case 'translate':
                  case 'wikipedia':
                    final text = _selectedText;
                    if (text != null && text.trim().isNotEmpty) {
                      final lookupAction = switch (action) {
                        'define' => LookupAction.define,
                        'translate' => LookupAction.translate,
                        _ => LookupAction.wikipedia,
                      };
                      unawaited(showLookupDialog(
                        context,
                        action: lookupAction,
                        query: text,
                      ));
                    }
                    break;
                  case 'cancel':
                    setState(() => _selectedText = null);
                    break;
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'copy',
                  child: ListTile(
                    leading: Icon(Icons.copy),
                    title: Text('Copiar texto'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                PopupMenuItem(
                  value: 'note',
                  child: ListTile(
                    leading: Icon(Icons.edit_note),
                    title: Text('Añadir nota'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                PopupMenuItem(
                  value: 'define',
                  child: ListTile(
                    leading: Icon(Icons.menu_book_outlined),
                    title: Text('Definir'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                PopupMenuItem(
                  value: 'translate',
                  child: ListTile(
                    leading: Icon(Icons.translate),
                    title: Text('Traducir'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                PopupMenuItem(
                  value: 'wikipedia',
                  child: ListTile(
                    leading: Icon(Icons.public),
                    title: Text('Buscar en Wikipedia'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                PopupMenuItem(
                  value: 'cancel',
                  child: ListTile(
                    leading: Icon(Icons.close),
                    title: Text('Cancelar selección'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnnotationsSidePanel() {
    return AnnotationsPanel(
      annotations: _annotations,
      showPage: false,
      sortByPage: false,
      onClose: () => setState(() => _showAnnotationsPanel = false),
      onJump: _jumpToAnnotation,
      onEdit: (annotation) => unawaited(_editAnnotation(annotation)),
      onDelete: (annotation) => unawaited(_deleteAnnotation(annotation)),
    );
  }

  Future<void> _showAnnotationsSheet() {
    return showAnnotationsBottomSheet(
      context,
      annotations: _annotations,
      showPage: false,
      sortByPage: false,
      onJump: _jumpToAnnotation,
      onEdit: (annotation) => unawaited(_editAnnotation(annotation)),
      onDelete: (annotation) => unawaited(_deleteAnnotation(annotation)),
    );
  }

  void _toggleAnnotationsPanel() {
    if (isWideAnnotationsLayout(context)) {
      setState(() => _showAnnotationsPanel = !_showAnnotationsPanel);
    } else {
      unawaited(_showAnnotationsSheet());
    }
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    if (_loading) {
      return Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          bottom: ReaderProgressBar(value: _progress, loading: true),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              loc?.loadingComic ?? 'Cargando tu libro...',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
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
                const Icon(Icons.error_outline,
                    color: Colors.redAccent, size: 56),
                const SizedBox(height: 12),
                Text(_error ?? 'Could not open this EPUB.',
                    textAlign: TextAlign.center),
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
    final appIsDark = Theme.of(context).brightness == Brightness.dark;
    final readerBackground =
        Color(_readerColors.effectiveBackground(appIsDark));
    final readerForeground =
        Color(_readerColors.effectiveForeground(appIsDark));

    return Focus(
      autofocus: true,
      onKeyEvent: _handleKey,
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
          bottom: ReaderProgressBar(value: _progress, loading: _loading),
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
            EpubFontMenuButton(
              selected: _fontOption,
              onSelected: (option) => unawaited(_setFontOption(option)),
            ),
            EpubColorsButton(
              current: _readerColors,
              onSelected: (colors) => unawaited(_setReaderColors(colors)),
            ),
            IconButton(
              tooltip: 'Anotaciones (${_annotations.length})',
              icon: const Icon(Icons.bookmarks_outlined),
              color: _showAnnotationsPanel && isWideAnnotationsLayout(context)
                  ? Theme.of(context).colorScheme.primary
                  : null,
              onPressed: _toggleAnnotationsPanel,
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
              icon: Icon(
                  _audioPath.isEmpty ? Icons.audiotrack : Icons.queue_music),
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
        body: ColoredBox(
          color: readerBackground,
          child: Row(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Column(
                      children: [
                        if (_audioPath.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 4),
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
                              constraints: const BoxConstraints(maxWidth: 800),
                              child: SelectionArea(
                                onSelectionChanged: _onSelectionChanged,
                                child: EpubView(
                                  (url) {
                                    logger.d('External link pressed: $url');
                                    final uri = Uri.tryParse(url);
                                    if (uri != null) {
                                      launchUrl(uri,
                                          mode: LaunchMode.externalApplication);
                                    }
                                  },
                                  controller: _epubController!,
                                  builders:
                                      EpubViewBuilders<DefaultBuilderOptions>(
                                    options: DefaultBuilderOptions(
                                      textStyle: TextStyle(
                                        height: 1.25,
                                        fontSize: 16,
                                        color: readerForeground,
                                        fontFamily: _fontOption.previewFamily,
                                        fontFamilyFallback:
                                            _fontOption.isBookDefault
                                                ? null
                                                : _fontOption.fallbackFamilies,
                                      ),
                                    ),
                                  ),
                                  onDocumentLoaded: (document) {
                                    logger.d(
                                        'Document loaded: ${document.Title}');
                                    Future.delayed(
                                        const Duration(milliseconds: 700), () {
                                      if (mounted)
                                        _goToSavedChapter(_epubController!);
                                    });
                                  },
                                  onChapterChanged: (chapter) {
                                    final cfi =
                                        _epubController!.generateEpubCfi();
                                    final label = chapter?.chapter?.Title
                                            ?.replaceAll('\n', ' ')
                                            .trim() ??
                                        '';
                                    final totalChapters = _epubController
                                            ?.tableOfContents()
                                            .length ??
                                        0;
                                    final progress = computeLegacyEpubProgress(
                                      chapterNumber:
                                          chapter?.chapterNumber ?? 0,
                                      chapterProgressPercent:
                                          chapter?.progress ?? 0,
                                      totalChapters: totalChapters,
                                    );
                                    if (cfi != null &&
                                        cfi.isNotEmpty &&
                                        cfi != 'error') {
                                      _currentCfi = cfi;
                                      _updateChapter(cfi,
                                          progressPercent: progress * 100);
                                    }
                                    if (mounted) {
                                      setState(() {
                                        if (label.isNotEmpty)
                                          _chapterLabel = label;
                                        _progress = progress;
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
              if (_showAnnotationsPanel &&
                  isWideAnnotationsLayout(context)) ...[
                const VerticalDivider(width: 1),
                SizedBox(width: 340, child: _buildAnnotationsSidePanel()),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
