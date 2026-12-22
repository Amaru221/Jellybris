// EPUB reader powered by Epub.js inside a WebView (WebView2 on Windows,
// native WebView on Android/iOS/macOS).
//
// Platforms without a supported WebView (Linux, decision D-10) and any WebView
// failure fall back to LegacyEpubReader (jellybook_epub_view).

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/l10n.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/screens/AudioPicker.dart';
import 'package:jellybris/screens/readingScreens/legacyEpubReader.dart';
import 'package:jellybris/services/book_annotation_repository.dart';
import 'package:jellybris/services/reader_settings_controller.dart';
import 'package:jellybris/services/reading_lookup_service.dart';
import 'package:jellybris/services/tts_service.dart';
import 'package:jellybris/utils/annotation_id.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/utils/epub_font_options.dart';
import 'package:jellybris/utils/epub_page_layout.dart';
import 'package:jellybris/utils/epub_reader_colors.dart';
import 'package:jellybris/utils/epub_text_fix.dart';
import 'package:jellybris/utils/page_transition.dart';
import 'package:jellybris/variables.dart';
import 'package:jellybris/widgets/AudioPlayerWidget.dart';
import 'package:jellybris/widgets/annotation_editor_dialog.dart';
import 'package:jellybris/widgets/annotations_panel.dart';
import 'package:jellybris/widgets/epub_font_menu_button.dart';
import 'package:jellybris/widgets/epub_reading_colors_dialog.dart';
import 'package:jellybris/widgets/lookup_dialog.dart';
import 'package:jellybris/widgets/page_turn_transition.dart';
import 'package:jellybris/widgets/reader_progress_bar.dart';
import 'package:jellybris/widgets/shortcuts_help_dialog.dart';
import 'package:jellybris/widgets/tts_panel.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:window_manager/legacy.dart';
import 'package:jellybris/services/reader_sync_lifecycle.dart';

class EpubReader extends StatefulWidget {
  final String title;
  final String comicId;
  final String? initialCfi;

  const EpubReader({
    super.key,
    required this.title,
    required this.comicId,
    this.initialCfi,
  });

  @override
  State<EpubReader> createState() => _EpubReaderState();
}

class _PendingEpubSelection {
  final String cfi;
  final String selectedText;

  const _PendingEpubSelection({
    required this.cfi,
    required this.selectedText,
  });
}

class _EpubReaderState extends State<EpubReader> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  InAppWebViewController? _webViewController;
  bool _useFallback = false;
  bool _loading = true;
  bool _contentLoading = true;
  String? _error;
  String _epubBase64 = '';
  String _initialCfi = '';
  String _userId = '';
  _PendingEpubSelection? _pendingSelection;
  bool _annotationDialogOpen = false;
  bool _showAnnotationsPanel = false;
  EpubPageLayout _pageLayout = EpubPageLayout.single;
  EpubFontOption _fontOption = epubFontOptions.first;
  int _fontScale = epubDefaultFontScale;
  EpubReaderColors _readerColors = const EpubReaderColors.followApp();
  String? _lastJumpedAnnotationId;
  Entry? _entry;
  BookAnnotationRepository? _repository;
  List<BookAnnotation> _annotations = [];
  List<Map<String, dynamic>> _toc = [];
  String _chapterTitle = '';
  double _progress = 0;
  String _audioPath = '';
  Timer? _saveTimer;
  String _pendingCfi = '';
  double _pendingProgress = 0;
  late final ReaderSyncLifecycle _syncLifecycle;
  final TtsController _ttsController = TtsController();
  final Map<int, Completer<String>> _chapterTextRequests = {};
  final Map<String, String> _chapterTextCache = {};
  int _nextChapterTextRequestId = 0;
  String _lastTtsHighlightKey = '';
  final PageTurnHostController _pageTurnHostController =
      PageTurnHostController();
  PageTransitionMode _pageTransitionMode = PageTransitionMode.pageTurn;
  String _readingDirection = 'LTR';
  bool _epubReady = false;
  bool _pageTurnActive = false;

  @override
  void initState() {
    super.initState();
    _syncLifecycle = ReaderSyncLifecycle(
      itemId: widget.comicId,
      onAnnotationsReloaded: _reloadAnnotationsFromLocal,
      isActive: () => mounted,
    );
    _syncLifecycle.start(startSession: !Platform.isLinux);
    _ttsController.addListener(_onTtsChanged);
    if (Platform.isLinux) {
      // D-10: Linux keeps the classic reader until a CEF/WebView backend is
      // integrated.
      _useFallback = true;
      _loading = false;
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _syncLifecycle.dispose();
    _saveTimer?.cancel();
    if (_pendingCfi.isNotEmpty) {
      unawaited(_saveProgress());
    }
    for (final pending in _chapterTextRequests.values) {
      if (!pending.isCompleted) pending.complete('');
    }
    _chapterTextRequests.clear();
    _epubReady = false;
    _pageTurnActive = false;
    _ttsController.removeListener(_onTtsChanged);
    _ttsController.dispose();
    super.dispose();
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
    await _syncLifecycle.syncOnOpen(context);
  }

  void _notifyAnnotationLocalChange() {
    _syncLifecycle.notifyLocalChange();
  }

  Future<void> _load() async {
    try {
      final isar = Isar.getInstance();
      if (isar == null) throw 'La base de datos local no está disponible.';
      final entry =
          await isar.entrys.where().idEqualTo(widget.comicId).findFirst();
      if (entry == null) throw 'Este libro no está en la base de datos local.';
      final path = entry.filePath;
      if (path.isEmpty || !await File(path).exists()) {
        throw 'No se encontró el archivo EPUB:\n$path';
      }

      final prefs = await SharedPreferences.getInstance();
      unawaited(_ttsController.applyPreferences(prefs));
      final userId = prefs.getString('UserId') ?? '';
      final readerSettings = await ReaderSettingsController.instance
          .resolveSettingsForBook(prefs, widget.comicId);
      final pageLayout = parseEpubPageLayout(readerSettings.epubPageLayout);
      final fontOption = epubFontOptionById(readerSettings.epubFontFamily);
      final fontScale = clampEpubFontScale(readerSettings.epubFontScale);
      final readerColors = readerSettings.readerColors;
      final transitionMode = parsePageTransitionMode(
          prefs.getString(pageTransitionPreference));
      final readingDirection = readerSettings.readingDirection;
      final repository = BookAnnotationRepository(isar);
      final annotations = await repository.listForBook(
        itemId: widget.comicId,
        userId: userId,
        formats: const {'epub'},
      );
      final bytes = await File(path).readAsBytes();
      final base64 = base64Encode(bytes);

      if (!mounted) return;
      setState(() {
        _entry = entry;
        _repository = repository;
        _userId = userId;
        _pageLayout = pageLayout;
        _fontOption = fontOption;
        _fontScale = fontScale;
        _readerColors = readerColors;
        _pageTransitionMode = transitionMode;
        _readingDirection = readingDirection;
        _annotations = annotations;
        _epubBase64 = base64;
        _initialCfi = (widget.initialCfi?.trim().isNotEmpty ?? false)
            ? widget.initialCfi!.trim()
            : entry.epubCfi;
        _chapterTitle = widget.title;
        _loading = false;
        _contentLoading = true;
      });
      unawaited(_syncAnnotationsOnOpen());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
        _contentLoading = false;
      });
    }
  }

  void _switchToFallback() {
    _saveTimer?.cancel();
    if (_pendingCfi.isNotEmpty) {
      unawaited(_saveProgress());
    }
    setState(() {
      _useFallback = true;
      _error = null;
    });
  }

  // ---------------------------------------------------------------------------
  // JS -> Dart handlers
  // ---------------------------------------------------------------------------

  Map<String, dynamic> _firstArg(dynamic args) {
    if (args is List && args.isNotEmpty && args.first is Map) {
      return Map<String, dynamic>.from(args.first as Map);
    }
    return <String, dynamic>{};
  }

  Future<Map<String, dynamic>> _bookPayload() async {
    final dark = mounted && Theme.of(context).brightness == Brightness.dark;
    return {
      'epubBase64': _epubBase64,
      'cfi': _initialCfi,
      'theme': dark ? 'dark' : 'light',
      'doublePage': _pageLayout == EpubPageLayout.doublePage,
      'fontFamily': _fontOption.cssStack,
      'fontScale': _fontScale,
      'backgroundColor': _readerColors.background,
      'textColor': _readerColors.foreground,
      'annotations': _annotations
          .where((a) => !a.isDeleted && a.cfiStart.isNotEmpty)
          .map((a) => {
                'id': a.id,
                'cfiStart': a.cfiStart,
                'cfiEnd': a.cfiEnd,
                'color': a.color,
                'note': a.note,
                'kind': a.kind.name,
              })
          .toList(),
    };
  }

  void _handleToc(dynamic args) {
    final data = _firstArg(args);
    final raw = data['toc'];
    final toc = <Map<String, dynamic>>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          toc.add({
            'label': (item['label'] ?? '').toString(),
            'href': (item['href'] ?? '').toString(),
            'depth': item['depth'] is num ? (item['depth'] as num).toInt() : 0,
          });
        }
      }
    }
    if (mounted) setState(() => _toc = toc);
  }

  void _handleRelocated(dynamic args) {
    final data = _firstArg(args);
    final cfi = (data['cfi'] ?? '').toString();
    if (cfi.isEmpty) return;
    final pct = data['percentage'] is num
        ? (data['percentage'] as num).toDouble()
        : 0.0;
    final chapter = (data['chapter'] ?? '').toString().trim();

    _pendingCfi = cfi;
    _pendingProgress = pct;
    if (_pendingSelection != null) {
      unawaited(_clearEpubSelection());
    }
    if (mounted) {
      setState(() {
        _progress = pct.clamp(0.0, 1.0);
        if (chapter.isNotEmpty) _chapterTitle = chapter;
        _contentLoading = false;
      });
    }
    _scheduleSave();
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(Duration(seconds: 1), _saveProgress);
  }

  Future<void> _saveProgress() async {
    final entry = _entry;
    if (entry == null || _pendingCfi.isEmpty) return;
    final isar = Isar.getInstance();
    if (isar == null) return;
    entry.epubCfi = _pendingCfi;
    entry.progress = (_pendingProgress * 100).clamp(0.0, 100.0).toDouble();
    await isar.writeTxn(() async {
      await isar.entrys.put(entry);
    });
    unawaited(_syncLifecycle.notifyProgressChanged(
      itemId: widget.comicId,
      percentage: entry.progress,
      position: entry.epubCfi,
      isFinished: entry.progress >= 100,
      chapterTitle: _chapterTitle,
    ));
  }

  String get _currentBookmarkCfi =>
      _pendingCfi.isNotEmpty ? _pendingCfi : _initialCfi;

  bool _isCurrentPositionBookmarked() {
    final cfi = _currentBookmarkCfi;
    if (cfi.isEmpty) return false;
    return _annotations.any((annotation) =>
        !annotation.isDeleted &&
        annotation.kind == AnnotationKind.bookmark &&
        annotation.cfiStart == cfi);
  }

  Future<void> _toggleBookmark() async {
    final cfi = _currentBookmarkCfi;
    if (cfi.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.waitChapterLoad)),
      );
      return;
    }
    final repository = _repository;
    if (repository == null) return;
    final existing = _annotations
        .where((annotation) =>
            !annotation.isDeleted &&
            annotation.kind == AnnotationKind.bookmark &&
            annotation.cfiStart == cfi)
        .toList();
    if (existing.isNotEmpty) {
      for (final annotation in existing) {
        await _deleteAnnotation(annotation);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.bookmarkRemoved)),
        );
      }
      return;
    }
    final now = DateTime.now().toUtc();
    final annotation = BookAnnotation(
      id: _newAnnotationId(),
      itemId: widget.comicId,
      userId: _userId,
      kind: AnnotationKind.bookmark,
      format: 'epub',
      cfiStart: cfi,
      selectedText:
          _chapterTitle.isNotEmpty ? _chapterTitle : widget.title,
      color: 0xFFFFC107,
      createdAt: now,
      updatedAt: now,
      dirty: true,
    );
    await repository.save(annotation);
    _notifyAnnotationLocalChange();
    if (!mounted) return;
    setState(() => _annotations.add(annotation));
    await _applyAnnotationToJs(annotation);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.bookmarkAdded)),
      );
    }
  }

  Future<void> _handleSelected(dynamic args) async {
    final data = _firstArg(args);
    final cfi = (data['cfiRange'] ?? '').toString();
    final selectedText =
        stripWordJoiners((data['selectedText'] ?? '').toString()).trim();
    if (cfi.isEmpty) return;
    if (!mounted) return;
    setState(() {
      _pendingSelection = _PendingEpubSelection(
        cfi: cfi,
        selectedText: selectedText,
      );
    });
  }

  Future<void> _clearEpubSelection() async {
    if (mounted) {
      setState(() => _pendingSelection = null);
    }
    await _callJs('window.JellybrisReader.clearSelection();');
  }

  Future<void> _savePendingSelection(
      {int? color, bool withNote = false}) async {
    final selection = _pendingSelection;
    if (selection == null) return;
    var selectedColor = color ?? kAnnotationColors.first;
    var note = '';
    if (withNote) {
      if (_annotationDialogOpen) return;
      _annotationDialogOpen = true;
      final draft = await showAnnotationEditorDialog(
        context,
        title: 'Nueva anotación',
        initialColor: selectedColor,
        previewText: selection.selectedText,
      );
      _annotationDialogOpen = false;
      if (draft == null) return;
      selectedColor = draft.color;
      note = draft.note;
    }
    final repository = _repository;
    if (repository == null) return;
    final now = DateTime.now().toUtc();
    final annotation = BookAnnotation(
      id: _newAnnotationId(),
      itemId: widget.comicId,
      userId: _userId,
      kind: note.isEmpty ? AnnotationKind.highlight : AnnotationKind.note,
      format: 'epub',
      cfiStart: selection.cfi,
      selectedText: selection.selectedText,
      note: note,
      color: selectedColor,
      createdAt: now,
      updatedAt: now,
      dirty: true,
    );
    await repository.save(annotation);
    _notifyAnnotationLocalChange();
    if (!mounted) return;
    setState(() {
      _annotations.add(annotation);
      _pendingSelection = null;
    });
    await _applyAnnotationToJs(annotation);
    await _callJs('window.JellybrisReader.clearSelection();');
  }

  Future<void> _editAnnotation(BookAnnotation annotation) async {
    if (_annotationDialogOpen) return;
    _annotationDialogOpen = true;
    final isBookmark = annotation.kind == AnnotationKind.bookmark;
    final draft = await showAnnotationEditorDialog(
      context,
      title: isBookmark ? 'Editar marcador' : 'Editar anotación',
      initialColor: annotation.color,
      initialNote: annotation.note,
      showColors: !isBookmark,
      previewText: annotation.selectedText,
    );
    _annotationDialogOpen = false;
    if (draft == null || !mounted) return;
    annotation
      ..color = draft.color
      ..note = draft.note;
    if (!isBookmark) {
      annotation.kind =
          draft.note.isEmpty ? AnnotationKind.highlight : AnnotationKind.note;
    }
    final repository = _repository;
    if (repository == null) return;
    await repository.save(annotation);
    _notifyAnnotationLocalChange();
    if (!mounted) return;
    setState(() {});
    await _applyAnnotationToJs(annotation);
  }

  Future<void> _deleteAnnotation(BookAnnotation annotation) async {
    final repository = _repository;
    if (repository != null) {
      await repository.softDelete(annotation.id);
      _notifyAnnotationLocalChange();
    }
    if (!mounted) return;
    setState(() => _annotations.removeWhere((a) => a.id == annotation.id));
    await _callJs(
        'window.JellybrisReader.removeAnnotation(${jsonEncode(annotation.id)});');
  }

  Future<void> _updateAnnotationColor(
      BookAnnotation annotation, int color) async {
    annotation.color = color;
    final repository = _repository;
    if (repository != null) {
      await repository.save(annotation);
      _notifyAnnotationLocalChange();
    }
    if (mounted) setState(() {});
    await _applyAnnotationToJs(annotation);
  }

  Future<void> _copyText(String text) async {
    final value = text.trim();
    if (value.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.textCopiedToClipboard)),
      );
    }
  }

  Future<void> _showAnnotationActionSheet(BookAnnotation annotation) async {
    final isBookmark = annotation.kind == AnnotationKind.bookmark;
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                leading: Icon(
                  isBookmark
                      ? Icons.bookmark
                      : annotation.kind == AnnotationKind.note
                          ? Icons.sticky_note_2
                          : Icons.border_color,
                  color: isBookmark ? Colors.amber.shade700 : null,
                ),
                title: Text(
                  isBookmark
                      ? 'Marcador'
                      : annotation.kind == AnnotationKind.note
                          ? 'Nota'
                          : 'Subrayado',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: annotation.selectedText.isEmpty
                    ? (annotation.note.isEmpty ? null : Text(annotation.note))
                    : Text(
                        annotation.selectedText.length > 140
                            ? '${annotation.selectedText.substring(0, 140)}…'
                            : annotation.selectedText,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
              ),
              if (annotation.note.isNotEmpty &&
                  annotation.selectedText.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(annotation.note),
                ),
              if (!isBookmark) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Text(context.l10n.color,
                      style: Theme.of(sheetContext).textTheme.labelLarge),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Row(
                    children: [
                      for (final color in kAnnotationColors)
                        Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: InkWell(
                            key: Key('epubSheetColor-$color'),
                            customBorder: const CircleBorder(),
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              _updateAnnotationColor(annotation, color);
                            },
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: Color(color),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: annotation.color == color
                                      ? Theme.of(sheetContext)
                                          .colorScheme
                                          .primary
                                      : Colors.transparent,
                                  width: 3,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              ListTile(
                key: const Key('annotationEditButton'),
                leading: const Icon(Icons.edit_outlined),
                title: Text(isBookmark ? 'Editar marcador' : context.l10n.editNote),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(_editAnnotation(annotation));
                },
              ),
              if (!isBookmark && annotation.selectedText.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.copy_outlined),
                  title: Text(context.l10n.copyText),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(_copyText(annotation.selectedText));
                  },
                ),
              ListTile(
                key: Key('annotationDeleteButton'),
                leading: Icon(Icons.delete_outline),
                title: Text(context.l10n.actionDelete),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(_deleteAnnotation(annotation));
                },
              ),
              ListTile(
                leading: Icon(Icons.close),
                title: Text(context.l10n.actionClose),
                onTap: () => Navigator.of(sheetContext).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleAnnotationClicked(dynamic args) async {
    final data = _firstArg(args);
    final id = (data['id'] ?? '').toString();
    if (id.isEmpty) return;
    final index = _annotations.indexWhere((a) => a.id == id && !a.isDeleted);
    if (index < 0) return;
    await _showAnnotationActionSheet(_annotations[index]);
  }

  Future<void> _showSelectionContextMenu() async {
    final selection = _pendingSelection;
    if (selection == null) return;
    final existing = _annotations
        .where((a) => a.cfiStart == selection.cfi && !a.isDeleted)
        .toList();
    final preview = selection.selectedText.length > 140
        ? '${selection.selectedText.substring(0, 140)}…'
        : selection.selectedText;
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  '«$preview»',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontStyle: FontStyle.italic),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Text(
                  existing.isEmpty ? 'Resaltar' : 'Cambiar color',
                  style: Theme.of(sheetContext).textTheme.labelLarge,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Row(
                  children: [
                    for (final color in kAnnotationColors)
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: InkWell(
                          key: Key('epubMenuColor-$color'),
                          customBorder: CircleBorder(),
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            if (existing.isEmpty) {
                              unawaited(_savePendingSelection(color: color));
                            } else {
                              unawaited(_updateAnnotationColor(
                                  existing.first, color));
                              unawaited(_clearEpubSelection());
                            }
                          },
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: Color(color),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: existing.isNotEmpty &&
                                        existing.first.color == color
                                    ? Theme.of(sheetContext).colorScheme.primary
                                    : Colors.transparent,
                                width: 3,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              ListTile(
                key: Key('epubSelectionNoteButton'),
                leading: Icon(Icons.edit_note),
                title: Text(existing.isEmpty ? 'Añadir nota' : 'Editar nota'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  if (existing.isEmpty) {
                    unawaited(_savePendingSelection(withNote: true));
                  } else {
                    unawaited(_editAnnotation(existing.first));
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.copy_outlined),
                title: Text(context.l10n.actionCopy),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(_copyText(selection.selectedText));
                },
              ),
              ListTile(
                key: Key('epubSelectionTtsButton'),
                leading: Icon(Icons.record_voice_over_outlined),
                title: Text(context.l10n.readAloud),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(speakTextWithFeedback(
                    context,
                    _ttsController,
                    selection.selectedText,
                    title: 'Texto seleccionado',
                  ));
                },
              ),
              for (final action in lookupSelectionActions)
                ListTile(
                  key: Key('epubSelectionLookup-${action.name}'),
                  leading: Icon(_lookupActionIcon(action)),
                  title: Text(action.label),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(showLookupDialog(
                      context,
                      action: action,
                      query: selection.selectedText,
                    ));
                  },
                ),
              if (existing.isNotEmpty)
                ListTile(
                  leading: Icon(Icons.delete_outline),
                  title: Text(context.l10n.actionDelete),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(_deleteAnnotation(existing.first));
                    unawaited(_clearEpubSelection());
                  },
                ),
              ListTile(
                leading: Icon(Icons.close),
                title: Text(context.l10n.cancel),
                onTap: () => Navigator.of(sheetContext).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _createNoteShortcut() async {
    if (_pendingSelection != null) {
      await _savePendingSelection(withNote: true);
      return;
    }
    if (_annotationDialogOpen) return;
    _annotationDialogOpen = true;
    final draft = await showAnnotationEditorDialog(
      context,
      title: 'Nueva nota',
      showColors: false,
      requireNote: true,
      previewText: _chapterTitle,
    );
    _annotationDialogOpen = false;
    if (draft == null || !mounted) return;
    final repository = _repository;
    if (repository == null) return;
    final cfi = _pendingCfi.isNotEmpty ? _pendingCfi : _initialCfi;
    final now = DateTime.now().toUtc();
    final annotation = BookAnnotation(
      id: _newAnnotationId(),
      itemId: widget.comicId,
      userId: _userId,
      kind: AnnotationKind.note,
      format: 'epub',
      cfiStart: cfi,
      selectedText: _chapterTitle,
      note: draft.note,
      color: kAnnotationColors.first,
      createdAt: now,
      updatedAt: now,
      dirty: true,
    );
    await repository.save(annotation);
    _notifyAnnotationLocalChange();
    if (!mounted) return;
    setState(() => _annotations.add(annotation));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.noteSaved)),
    );
  }

  void _jumpAnnotation(int direction) {
    if (_annotations.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.noAnnotationsInBook)),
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
    _lastJumpedAnnotationId = annotation.id;
    if (annotation.cfiStart.isNotEmpty) {
      unawaited(_callJs(
          'window.JellybrisReader.goTo(${jsonEncode(annotation.cfiStart)});'));
    }
    final label =
        annotation.note.isNotEmpty ? annotation.note : annotation.selectedText;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Anotación ${nextIndex + 1}/${sorted.length}${label.isEmpty ? '' : ': $label'}',
        ),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _showShortcutsHelp() {
    showKeyboardShortcutsDialog(
      context,
      title: 'Atajos de teclado · EPUB',
      entries: [
        ShortcutHelpEntry(keys: '← / →', action: 'Página anterior / siguiente'),
        ShortcutHelpEntry(keys: 'AvPág / Espacio', action: 'Página siguiente'),
        ShortcutHelpEntry(keys: 'RePág', action: 'Página anterior'),
        ShortcutHelpEntry(keys: 'Inicio', action: 'Ir al principio del libro'),
        ShortcutHelpEntry(keys: 'F11', action: 'Pantalla completa'),
        ShortcutHelpEntry(
            keys: 'N',
            action: 'Añadir nota a la selección o posición actual'),
        ShortcutHelpEntry(
            keys: 'B',
            action: 'Añadir o quitar marcador en la posición actual'),
        ShortcutHelpEntry(
            keys: '[ / ]', action: 'Anotación anterior / siguiente'),
        ShortcutHelpEntry(keys: 'Escape', action: 'Cancelar selección'),
        ShortcutHelpEntry(
            keys: 'Clic derecho sobre selección',
            action: 'Menú contextual: color, nota, copiar, editar, eliminar'),
        ShortcutHelpEntry(keys: '? / F1', action: 'Mostrar esta ayuda'),
      ],
    );
  }

  void _handleShortcutKeyString(String key) {
    switch (key) {
      case 'F11':
        unawaited(_toggleFullscreen());
        break;
      case '?':
      case 'F1':
        _showShortcutsHelp();
        break;
      case 'n':
      case 'N':
        unawaited(_createNoteShortcut());
        break;
      case 'b':
      case 'B':
        unawaited(_toggleBookmark());
        break;
      case '[':
        _jumpAnnotation(-1);
        break;
      case ']':
        _jumpAnnotation(1);
        break;
      case 'Escape':
        unawaited(_clearEpubSelection());
        break;
    }
  }

  Future<void> _handleExternalLink(dynamic args) async {
    final data = _firstArg(args);
    final raw = (data['url'] ?? '').toString();
    final uri = Uri.tryParse(raw);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      logger.w('Could not open external link $raw: $e');
    }
  }

  void _handleError(dynamic args) {
    final data = _firstArg(args);
    final message = (data['message'] ?? 'Error desconocido').toString();
    logger.e('EPUB WebView error: $message');
    if (mounted) {
      setState(() {
        _error = message;
        _contentLoading = false;
      });
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers Dart -> JS
  // ---------------------------------------------------------------------------

  String _newAnnotationId() => newAnnotationId();

  Future<void> _applyAnnotationToJs(BookAnnotation annotation) async {
    final map = {
      'id': annotation.id,
      'cfiStart': annotation.cfiStart,
      'cfiEnd': annotation.cfiEnd,
      'color': annotation.color,
      'note': annotation.note,
      'kind': annotation.kind.name,
    };
    await _callJs('window.JellybrisReader.addAnnotation(${jsonEncode(map)});');
  }

  Future<void> _callJs(String source) async {
    final controller = _webViewController;
    if (controller == null) return;
    try {
      await controller.evaluateJavascript(source: source);
    } catch (e) {
      logger.w('EPUB JS call failed: $e');
    }
  }

  Future<void> _goToHref(String href) async {
    await _callJs('window.JellybrisReader.goTo(${jsonEncode(href)});');
  }

  Future<void> _toggleFullscreen() async {
    if (!isDesktopPlatform) return;
    final isFull = await windowManager.isFullScreen();
    await windowManager.setFullScreen(!isFull);
  }

  Future<void> _togglePageLayout() async {
    final next = _pageLayout == EpubPageLayout.doublePage
        ? EpubPageLayout.single
        : EpubPageLayout.doublePage;
    setState(() => _pageLayout = next);
    unawaited(_callJs(
        'window.JellybrisReader.setDoublePage(${next == EpubPageLayout.doublePage});'));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          epubPageLayoutPreference, epubPageLayoutValue(next));
      await ReaderSettingsController.instance.markLocalSettingsChanged(prefs);
    } catch (e) {
      logger.w('Could not persist EPUB page layout: $e');
    }
  }

  Future<void> _setFontOption(EpubFontOption option) async {
    if (option.id == _fontOption.id) return;
    setState(() => _fontOption = option);
    unawaited(_callJs(
        'window.JellybrisReader.setFontFamily(${jsonEncode(option.cssStack)});'));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(epubFontPreference, option.id);
      await ReaderSettingsController.instance.markLocalSettingsChanged(prefs);
    } catch (e) {
      logger.w('Could not persist EPUB font: $e');
    }
  }

  Future<void> _changeFontScale(int delta) async {
    final next = nextEpubFontScale(_fontScale, delta);
    if (next == _fontScale) return;
    setState(() => _fontScale = next);
    unawaited(_callJs('window.JellybrisReader.setFontScale($next);'));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(epubFontScalePreference, next);
      await ReaderSettingsController.instance.markLocalSettingsChanged(prefs);
    } catch (e) {
      logger.w('Could not persist EPUB font scale: $e');
    }
  }

  Future<void> _setReaderColors(EpubReaderColors colors) async {
    setState(() => _readerColors = colors);
    unawaited(_callJs(
        'window.JellybrisReader.setReadingColors(${jsonEncode(colors.background)}, ${jsonEncode(colors.foreground)});'));
    try {
      final prefs = await SharedPreferences.getInstance();
      await saveEpubReaderColors(prefs, colors);
      await ReaderSettingsController.instance.markLocalSettingsChanged(prefs);
    } catch (e) {
      logger.w('Could not persist EPUB colors: $e');
    }
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.f11) {
      unawaited(_toggleFullscreen());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.f1) {
      _showShortcutsHelp();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.slash &&
        HardwareKeyboard.instance.isShiftPressed) {
      _showShortcutsHelp();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyN) {
      unawaited(_createNoteShortcut());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyB) {
      unawaited(_toggleBookmark());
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
      if (_pendingSelection != null) {
        unawaited(_clearEpubSelection());
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.pageDown ||
        key == LogicalKeyboardKey.space) {
      unawaited(_turnEpubPage(forward: true));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.pageUp) {
      unawaited(_turnEpubPage(forward: false));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.home) {
      _callJs('window.JellybrisReader.goTo();');
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _onAudioPickerPressed() async {
    final result = await showAudioPicker(context);
    if (result != null && mounted) setState(() => _audioPath = result);
  }

  void _handleChapterTextCallback(dynamic args) {
    final data = _firstArg(args);
    final rawId = data['id'];
    final id = rawId is num ? rawId.toInt() : int.tryParse('$rawId');
    if (id == null) return;
    final completer = _chapterTextRequests.remove(id);
    if (completer == null || completer.isCompleted) return;
    completer.complete((data['text'] ?? '').toString());
  }

  bool _isUsableChapterText(String value) {
    final text = value.trim();
    if (text.isEmpty) return false;
    if (text == '{}' ||
        text == '[]' ||
        text == 'null' ||
        text == 'undefined' ||
        text == 'Promise {}' ||
        text == '[object Object]') {
      return false;
    }
    // Reject strings made only of punctuation/brackets/quotes.
    if (RegExp(r'''^[\s{}\[\]()<>"«»“”‘’.,;:!?…—–\-]+$''').hasMatch(text)) {
      return false;
    }
    return true;
  }

  Future<String> _evaluateJsString(String source) async {
    final controller = _webViewController;
    if (controller == null) return '';
    try {
      final result = await controller.evaluateJavascript(source: source);
      if (result is String) return result;
      return (result ?? '').toString();
    } catch (e) {
      logger.w('Could not extract EPUB chapter text: $e');
      return '';
    }
  }

  Future<String> _fetchChapterText(String href) async {
    final controller = _webViewController;
    if (controller == null) return '';
    final key = href.trim();
    final cached = _chapterTextCache[key];
    if (cached != null && cached.isNotEmpty) return cached;

    String text = '';
    if (key.isEmpty) {
      // Current rendered chapter: synchronous JS accessor, no Promise.
      text = await _evaluateJsString(
          'window.JellybrisReader.getCurrentChapterText();');
    } else {
      final id = ++_nextChapterTextRequestId;
      final completer = Completer<String>();
      _chapterTextRequests[id] = completer;
      // The JS side is async, so it reports the text through the
      // 'onChapterText' handler instead of returning a Promise (which
      // WebView2 serializes as "{}").
      unawaited(controller
          .evaluateJavascript(
        source:
            'window.JellybrisReader.requestChapterText($id, ${jsonEncode(key)});',
      )
          .then<void>((_) {}, onError: (Object e) {
        logger.w('Could not request EPUB chapter text: $e');
      }));
      try {
        text = await completer.future
            .timeout(Duration(seconds: 15), onTimeout: () => '');
      } catch (e) {
        logger.w('Could not await EPUB chapter text: $e');
        text = '';
      }
      _chapterTextRequests.remove(id);
    }

    text = text.trim();
    if (_isUsableChapterText(text)) {
      _chapterTextCache[key] = text;
      return text;
    }
    if (key.isEmpty) {
      // Last-resort fallback for the current chapter.
      final fallback = await _evaluateJsString(
          'window.JellybrisReader.getCurrentChapterText();');
      if (_isUsableChapterText(fallback)) {
        final cleaned = fallback.trim();
        _chapterTextCache[key] = cleaned;
        return cleaned;
      }
    }
    return '';
  }

  void _onTtsChanged() {
    if (!mounted) return;
    final controller = _ttsController;
    if (!controller.isActive || controller.currentUtterance == null) {
      if (_lastTtsHighlightKey.isNotEmpty) {
        _lastTtsHighlightKey = '';
        unawaited(_callJs('window.JellybrisReader.clearTtsHighlight();'));
      }
      return;
    }
    final utterance = controller.currentUtterance!;
    final key =
        '${controller.currentTitle}|${utterance.sentenceIndex}|${utterance.sentenceText}';
    if (key == _lastTtsHighlightKey) return;
    _lastTtsHighlightKey = key;
    final sentence = utterance.sentenceText.trim();
    if (sentence.isEmpty || _webViewController == null) return;
    unawaited(_callJs(
      'window.JellybrisReader.ttsHighlightSentence(${jsonEncode(sentence)});',
    ));
  }

  List<TtsSegment> _buildTtsSegments() {
    final segments = <TtsSegment>[];
    final selection = _pendingSelection;
    if (selection != null && selection.selectedText.trim().isNotEmpty) {
      segments.add(TtsSegment(
        title: 'Texto seleccionado',
        loadText: () async => selection.selectedText,
      ));
    }
    for (final item in _toc) {
      final href = (item['href'] ?? '').toString();
      final label = (item['label'] ?? '').toString().trim();
      if (href.isEmpty || label.isEmpty) continue;
      segments.add(TtsSegment(
        title: label,
        loadText: () => _fetchChapterText(href),
        onActivate: () => _goToHref(href),
      ));
    }
    if (segments.isEmpty) {
      segments.add(TtsSegment(
        title: _chapterTitle.isNotEmpty ? _chapterTitle : widget.title,
        loadText: () => _fetchChapterText(''),
      ));
    }
    return segments;
  }

  IconData _lookupActionIcon(LookupAction action) {
    switch (action) {
      case LookupAction.define:
        return Icons.menu_book_outlined;
      case LookupAction.translate:
        return Icons.translate;
      case LookupAction.wikipedia:
        return Icons.public;
    }
  }

  Future<void> _openTtsPanel() async {
    final segments = _buildTtsSegments();
    await showTtsPanel(
      context,
      controller: _ttsController,
      segments: segments,
    );
  }

  Future<PageSnapshot?> _captureWebViewSnapshot() async {
    final controller = _webViewController;
    if (controller == null) return null;
    try {
      final bytes = await controller
          .takeScreenshot()
          .timeout(Duration(milliseconds: 500));
      if (bytes == null || bytes.isEmpty) return null;
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final frame = await codec.getNextFrame();
        return PageSnapshot(image: frame.image);
      } finally {
        codec.dispose();
      }
    } catch (e) {
      logger.w('EPUB page snapshot failed: $e');
      return null;
    }
  }

  Future<void> _turnEpubPage({required bool forward}) async {
    if (_pageTurnActive || _pageTurnHostController.isAnimating) return;
    Future<void> rawTurn() => _callJs(
        'window.JellybrisReader.${forward ? 'nextRaw' : 'prevRaw'}();');

    final reduceMotion = shouldReducePageMotion(context);
    final vertical = _readingDirection.toUpperCase() == 'VERTICAL';
    final spreadOrVertical = _pageLayout == EpubPageLayout.doublePage || vertical;
    final mode = reduceMotion
        ? PageTransitionMode.disabled
        : effectivePageTransitionMode(
            _pageTransitionMode,
            doublePage: spreadOrVertical,
          );
    if (!_epubReady || mode == PageTransitionMode.disabled) {
      await rawTurn();
      return;
    }

    _pageTurnActive = true;
    var switched = false;
    try {
      final played = await _pageTurnHostController.play(
        mode: mode,
        forward: forward,
        rtl: _readingDirection.toUpperCase() == 'RTL',
        axis: vertical ? Axis.vertical : Axis.horizontal,
        reduceMotion: reduceMotion,
        onPageSwitched: () async {
          await rawTurn();
          switched = true;
          await WidgetsBinding.instance.endOfFrame;
        },
      );
      if (!played && !switched) {
        await rawTurn();
      }
    } catch (e) {
      logger.w('EPUB page transition failed: $e');
      if (!switched) await rawTurn();
    } finally {
      _pageTurnActive = false;
    }
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (_useFallback) {
      return LegacyEpubReader(
        title: widget.title,
        comicId: widget.comicId,
        initialCfi: widget.initialCfi,
      );
    }

    final loc = AppLocalizations.of(context);
    final compactLayout = useEpubBottomNavigation(
      isDesktop: isDesktopPlatform,
      width: MediaQuery.sizeOf(context).width,
    );
    final isBookmarked = _isCurrentPositionBookmarked();
    return Focus(
      autofocus: true,
      onKeyEvent: _handleKey,
      child: Scaffold(
        key: _scaffoldKey,
        appBar: AppBar(
          leading: IconButton(
            icon: Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text(
            _chapterTitle.isNotEmpty ? _chapterTitle : widget.title,
            overflow: TextOverflow.ellipsis,
          ),
          bottom: ReaderProgressBar(
            value: _progress,
            loading: _loading || _contentLoading,
          ),
          actions: [
            if (!compactLayout) ...[
              IconButton(
                key: Key('epubPreviousPageButton'),
                tooltip: 'Página anterior',
                icon: Icon(Icons.chevron_left),
                onPressed: _loading || _contentLoading
                    ? null
                    : () => unawaited(_turnEpubPage(forward: false)),
              ),
              IconButton(
                key: Key('epubNextPageButton'),
                tooltip: 'Página siguiente',
                icon: Icon(Icons.chevron_right),
                onPressed: _loading || _contentLoading
                    ? null
                    : () => unawaited(_turnEpubPage(forward: true)),
              ),
            ],
            IconButton(
              tooltip: 'Índice',
              icon: Icon(Icons.toc_rounded),
              onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
            ),
            IconButton(
              key: const Key('epubTtsButton'),
              tooltip: 'Leer en voz alta (TTS)',
              icon: const Icon(Icons.record_voice_over_outlined),
              onPressed: () => unawaited(_openTtsPanel()),
            ),
            IconButton(
              key: const Key('epubBookmarkButton'),
              tooltip: isBookmarked
                  ? 'Quitar marcador (B)'
                  : 'Añadir marcador (B)',
              icon: Icon(
                isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                color: isBookmarked ? Colors.amber : null,
              ),
              onPressed: _loading || _repository == null
                  ? null
                  : () => unawaited(_toggleBookmark()),
            ),
            if (!compactLayout) ...[
              if (isDesktopPlatform)
                IconButton(
                  tooltip: 'Pantalla completa (F11)',
                  icon: Icon(Icons.fullscreen),
                  onPressed: _toggleFullscreen,
                ),
              if (isDesktopPlatform)
                IconButton(
                  key: Key('epubPageLayoutButton'),
                  tooltip: _pageLayout == EpubPageLayout.doublePage
                      ? 'Vista de una página'
                      : 'Vista de doble página',
                  icon: Icon(_pageLayout == EpubPageLayout.doublePage
                      ? Icons.crop_portrait
                      : Icons.import_contacts),
                  onPressed: _togglePageLayout,
                ),
              EpubFontMenuButton(
                selected: _fontOption,
                onSelected: (option) => unawaited(_setFontOption(option)),
              ),
              IconButton(
                key: Key('epubFontDecreaseButton'),
                tooltip: 'Reducir tamaño de texto (${_fontScale}%)',
                icon: Icon(Icons.text_decrease),
                onPressed: _fontScale > epubMinFontScale
                    ? () => unawaited(_changeFontScale(-epubFontScaleStep))
                    : null,
              ),
              IconButton(
                key: Key('epubFontIncreaseButton'),
                tooltip: 'Aumentar tamaño de texto (${_fontScale}%)',
                icon: Icon(Icons.text_increase),
                onPressed: _fontScale < epubMaxFontScale
                    ? () => unawaited(_changeFontScale(epubFontScaleStep))
                    : null,
              ),
              EpubColorsButton(
                current: _readerColors,
                onSelected: (colors) => unawaited(_setReaderColors(colors)),
              ),
              IconButton(
                tooltip: 'Anotaciones (${_annotations.length})',
                icon: Icon(Icons.bookmarks_outlined),
                color: _showAnnotationsPanel && isWideAnnotationsLayout(context)
                    ? Theme.of(context).colorScheme.primary
                    : null,
                onPressed: _toggleAnnotationsPanel,
              ),
              IconButton(
                tooltip: 'Audio de acompañamiento',
                icon: Icon(
                    _audioPath.isEmpty ? Icons.audiotrack : Icons.queue_music),
                onPressed: _onAudioPickerPressed,
              ),
              SizedBox(width: 6),
            ],
          ],
        ),
        endDrawer: _buildTocDrawer(context),
        bottomNavigationBar:
            compactLayout ? _buildMobileBottomBar(context) : null,
        body: _buildBody(context, loc),
      ),
    );
  }

  Widget _buildMobileBottomBar(BuildContext context) {
    final theme = Theme.of(context);
    Widget compactIcon({
      Key? key,
      required String tooltip,
      required IconData icon,
      Color? color,
      required VoidCallback? onPressed,
    }) {
      return IconButton(
        key: key,
        tooltip: tooltip,
        icon: Icon(icon),
        color: color,
        iconSize: 22,
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        constraints: BoxConstraints(minWidth: 40, minHeight: 44),
        onPressed: onPressed,
      );
    }

    Widget item(Widget child) => Expanded(child: Center(child: child));

    return Material(
      color: theme.colorScheme.surface,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 52,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 620),
              child: Row(
                children: [
                  item(compactIcon(
                    key: Key('epubFontDecreaseButton'),
                    tooltip: 'Reducir tamaño de texto (${_fontScale}%)',
                    icon: Icons.text_decrease,
                    onPressed: _fontScale > epubMinFontScale
                        ? () => unawaited(_changeFontScale(-epubFontScaleStep))
                        : null,
                  )),
                  item(compactIcon(
                    key: Key('epubFontIncreaseButton'),
                    tooltip: 'Aumentar tamaño de texto (${_fontScale}%)',
                    icon: Icons.text_increase,
                    onPressed: _fontScale < epubMaxFontScale
                        ? () => unawaited(_changeFontScale(epubFontScaleStep))
                        : null,
                  )),
                  item(compactIcon(
                    key: Key('epubPreviousPageButton'),
                    tooltip: 'Página anterior',
                    icon: Icons.chevron_left,
                    onPressed: () =>
                        unawaited(_turnEpubPage(forward: false)),
                  )),
                  item(compactIcon(
                    key: Key('epubNextPageButton'),
                    tooltip: 'Página siguiente',
                    icon: Icons.chevron_right,
                    onPressed: () =>
                        unawaited(_turnEpubPage(forward: true)),
                  )),
                  item(EpubFontMenuButton(
                    compact: true,
                    selected: _fontOption,
                    onSelected: (option) => unawaited(_setFontOption(option)),
                  )),
                  item(EpubColorsButton(
                    compact: true,
                    current: _readerColors,
                    onSelected: (colors) => unawaited(_setReaderColors(colors)),
                  )),
                  item(compactIcon(
                    tooltip: 'Anotaciones (${_annotations.length})',
                    icon: Icons.bookmarks_outlined,
                    color: _showAnnotationsPanel &&
                            isWideAnnotationsLayout(context)
                        ? theme.colorScheme.primary
                        : null,
                    onPressed: _toggleAnnotationsPanel,
                  )),
                  item(compactIcon(
                    tooltip: 'Audio de acompañamiento',
                    icon: _audioPath.isEmpty
                        ? Icons.audiotrack
                        : Icons.queue_music,
                    onPressed: _onAudioPickerPressed,
                  )),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, AppLocalizations? loc) {
    if (_loading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            loc?.loadingComic ?? 'Cargando tu libro...',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline,
                  color: Colors.redAccent, size: 56),
              SizedBox(height: 12),
              Text(
                'No se pudo abrir el EPUB con el lector WebView.',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              SelectableText(
                _error!,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _error = null;
                        _loading = true;
                        _contentLoading = true;
                      });
                      _load();
                    },
                    icon: Icon(Icons.refresh),
                    label: Text(context.l10n.actionRetry),
                  ),
                  FilledButton.icon(
                    onPressed: _switchToFallback,
                    icon: Icon(Icons.menu_book_rounded),
                    label: Text(context.l10n.openClassicReader),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Column(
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
        TtsMiniBar(
          controller: _ttsController,
          onOpenPanel: () => unawaited(_openTtsPanel()),
        ),
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: PageTurnHost(
                        controller: _pageTurnHostController,
                        captureOverride: _captureWebViewSnapshot,
                        child: InAppWebView(
                        initialFile: 'assets/epub_reader/reader.html',
                        initialSettings: InAppWebViewSettings(
                          javaScriptEnabled: true,
                          allowFileAccessFromFileURLs: true,
                          allowUniversalAccessFromFileURLs: true,
                          isInspectable: kDebugMode,
                          supportZoom: false,
                          verticalScrollBarEnabled: false,
                          horizontalScrollBarEnabled: false,
                        ),
                        onWebViewCreated: (controller) {
                          _webViewController = controller;
                          controller.addJavaScriptHandler(
                            handlerName: 'getBook',
                            callback: (args) async => _bookPayload(),
                          );
                          controller.addJavaScriptHandler(
                            handlerName: 'onReady',
                            callback: (args) {
                              if (mounted) {
                                setState(() {
                                  if (_contentLoading) _contentLoading = false;
                                  _epubReady = true;
                                });
                              }
                              return null;
                            },
                          );
                          controller.addJavaScriptHandler(
                            handlerName: 'onPageTurn',
                            callback: (args) {
                              final data = _firstArg(args);
                              unawaited(_turnEpubPage(
                                forward: data['forward'] == true,
                              ));
                              return null;
                            },
                          );
                          controller.addJavaScriptHandler(
                            handlerName: 'onToc',
                            callback: (args) {
                              _handleToc(args);
                              return null;
                            },
                          );
                          controller.addJavaScriptHandler(
                            handlerName: 'onRelocated',
                            callback: (args) {
                              _handleRelocated(args);
                              return null;
                            },
                          );
                          controller.addJavaScriptHandler(
                            handlerName: 'onSelected',
                            callback: (args) async {
                              await _handleSelected(args);
                              return null;
                            },
                          );
                          controller.addJavaScriptHandler(
                            handlerName: 'onSelectionMenu',
                            callback: (args) {
                              unawaited(_showSelectionContextMenu());
                              return null;
                            },
                          );
                          controller.addJavaScriptHandler(
                            handlerName: 'onChapterText',
                            callback: (args) {
                              _handleChapterTextCallback(args);
                              return null;
                            },
                          );
                          controller.addJavaScriptHandler(
                            handlerName: 'onKeyShortcut',
                            callback: (args) {
                              final data = _firstArg(args);
                              _handleShortcutKeyString(
                                  (data['key'] ?? '').toString());
                              return null;
                            },
                          );
                          controller.addJavaScriptHandler(
                            handlerName: 'onAnnotationClicked',
                            callback: (args) async {
                              await _handleAnnotationClicked(args);
                              return null;
                            },
                          );
                          controller.addJavaScriptHandler(
                            handlerName: 'onExternalLink',
                            callback: (args) async {
                              await _handleExternalLink(args);
                              return null;
                            },
                          );
                          controller.addJavaScriptHandler(
                            handlerName: 'onError',
                            callback: (args) {
                              _handleError(args);
                              return null;
                            },
                          );
                        },
                        onReceivedError: (controller, request, error) {
                          if (request.isForMainFrame ?? true) {
                            _handleError([
                              {'message': error.description}
                            ]);
                          }
                        },
                      ),
                      ),
                    ),
                    if (_pendingSelection != null)
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 16,
                        child: Center(
                          child:
                              _buildSelectionBar(context, _pendingSelection!),
                        ),
                      ),
                  ],
                ),
              ),
              if (_showAnnotationsPanel &&
                  isWideAnnotationsLayout(context)) ...[
                VerticalDivider(width: 1),
                SizedBox(width: 340, child: _buildAnnotationsSidePanel()),
              ],
            ],
          ),
        ),
      ],
    );
  }

  void _jumpFromPanel(BookAnnotation annotation) {
    _lastJumpedAnnotationId = annotation.id;
    if (annotation.cfiStart.isNotEmpty) {
      unawaited(_callJs(
          'window.JellybrisReader.goTo(${jsonEncode(annotation.cfiStart)});'));
    }
  }

  Widget _buildAnnotationsSidePanel() {
    return AnnotationsPanel(
      annotations: _annotations,
      showPage: false,
      sortByPage: false,
      onClose: () => setState(() => _showAnnotationsPanel = false),
      onJump: _jumpFromPanel,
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
      onJump: _jumpFromPanel,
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

  Widget _buildSelectionBar(
    BuildContext context,
    _PendingEpubSelection selection,
  ) {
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
                    key: Key('epubColor-$color'),
                    customBorder: CircleBorder(),
                    onTap: () => _savePendingSelection(color: color),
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
            SizedBox(width: 4),
            TextButton.icon(
              key: Key('epubAddNoteButton'),
              onPressed: () => _savePendingSelection(withNote: true),
              icon: Icon(Icons.edit_note, size: 18),
              label: Text(context.l10n.note),
            ),
            IconButton(
              key: Key('epubSelectionMenuButton'),
              tooltip: 'Más opciones',
              icon: Icon(Icons.more_horiz),
              onPressed: _showSelectionContextMenu,
            ),
            IconButton(
              key: Key('epubClearSelectionButton'),
              tooltip: 'Cancelar selección',
              icon: Icon(Icons.close),
              onPressed: _clearEpubSelection,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTocDrawer(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return Drawer(
      width: 340,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Text(
                loc?.tableOfContents ?? 'Índice',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            Divider(height: 1),
            Expanded(
              child: _toc.isEmpty
                  ? Center(child: Text(context.l10n.loadingIndex))
                  : ListView.builder(
                      itemCount: _toc.length,
                      itemBuilder: (context, index) {
                        final item = _toc[index];
                        final depth = (item['depth'] as int?) ?? 0;
                        final label = (item['label'] ?? '').toString();
                        return InkWell(
                          onTap: () {
                            Navigator.of(context).pop();
                            _goToHref((item['href'] ?? '').toString());
                          },
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                                16.0 + depth * 14, 10, 16, 10),
                            child: Text(
                              label.isEmpty ? '—' : label,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: depth == 0
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
