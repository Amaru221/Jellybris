// Comic reader for extracted CBZ/CBR (image folders).
// Desktop-friendly: keyboard navigation, mouse dragging, zoom, page slider,
// optional background audio and per-page annotations (bookmarks, notes and
// highlighted areas) persisted in Isar.

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/providers/updatePagenum.dart';
import 'package:jellybris/screens/AudioPicker.dart';
import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/services/book_annotation_repository.dart';
import 'package:jellybris/services/reader_settings_controller.dart';
import 'package:jellybris/services/reading_session_tracker.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/utils/annotation_id.dart';
import 'package:jellybris/utils/annotation_rect_utils.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/utils/page_transition.dart';
import 'package:jellybris/variables.dart';
import 'package:jellybris/widgets/AudioPlayerWidget.dart';
import 'package:jellybris/widgets/annotation_editor_dialog.dart';
import 'package:jellybris/widgets/annotation_sync_banner.dart';
import 'package:jellybris/widgets/annotations_panel.dart';
import 'package:jellybris/widgets/page_turn_transition.dart';
import 'package:jellybris/widgets/reader_progress_bar.dart';
import 'package:jellybris/widgets/shortcuts_help_dialog.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/legacy.dart';

class CbrCbzReader extends StatefulWidget {
  final String title;
  final String comicId;
  final int? initialPage;

  const CbrCbzReader({
    super.key,
    required this.title,
    required this.comicId,
    this.initialPage,
  });

  @override
  State<CbrCbzReader> createState() => _CbrCbzReaderState();
}

class _CbrCbzReaderState extends State<CbrCbzReader> {
  static const _imageExtensions = {
    '.jpg',
    '.jpeg',
    '.png',
    '.gif',
    '.webp',
    '.bmp',
    '.tif',
    '.tiff',
  };

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  late String title;
  late String comicId;
  bool _loading = true;
  String? _error;
  List<String> _pages = [];
  int _currentIndex = 0;
  String _direction = 'ltr';
  String _audioPath = '';
  PageController? _pageController;
  final TransformationController _transformController =
      TransformationController();
  double _scale = 1.0;

  String _userId = '';
  String _annotationFormat = 'cbz';
  BookAnnotationRepository? _repository;
  List<BookAnnotation> _annotations = [];
  final Map<int, Size> _pageSizes = {};
  final Set<int> _pageSizeLoading = {};
  bool _annotatingArea = false;
  bool _showAnnotationsPanel = false;
  DateTime? _lastWheelTurnAt;
  String? _lastJumpedAnnotationId;
  Offset? _areaDragStart;
  Offset? _areaDragCurrent;
  bool _dialogOpen = false;
  int _lastAnnotationSyncGeneration = 0;
  final PageTurnHostController _pageTurnHostController =
      PageTurnHostController();
  PageTransitionMode _pageTransitionMode = PageTransitionMode.pageTurn;
  bool _pageTurnActive = false;
  int? _pendingTransitionTarget;

  bool get _isVertical => _direction == 'vertical';
  bool get _isRtl => _direction == 'rtl';

  @override
  void initState() {
    super.initState();
    title = widget.title;
    comicId = widget.comicId;
    _lastAnnotationSyncGeneration =
        AnnotationSyncController.instance.syncGeneration;
    AnnotationSyncController.instance.addListener(_onAnnotationSyncChanged);
    unawaited(
        ReadingSessionTracker.instance.startSession(itemId: widget.comicId));
    _load();
    _loadDirection();
  }

  @override
  void dispose() {
    AnnotationSyncController.instance.removeListener(_onAnnotationSyncChanged);
    unawaited(ReadingSessionTracker.instance.endSession());
    final pendingTarget = _pendingTransitionTarget;
    if (pendingTarget != null) {
      unawaited(_saveProgress(pendingTarget));
    }
    _pageTurnActive = false;
    _pendingTransitionTarget = null;
    _pageController?.dispose();
    _transformController.dispose();
    super.dispose();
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
      formats: const {'cbz', 'cbr'},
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

  Future<void> _loadDirection() async {
    final prefs = await SharedPreferences.getInstance();
    final readerSettings = await ReaderSettingsController.instance
        .resolveSettingsForBook(prefs, comicId);
    final mode = parsePageTransitionMode(
        prefs.getString(pageTransitionPreference));
    if (!mounted) return;
    setState(() {
      _direction = readerSettings.readingDirection.toLowerCase();
      _pageTransitionMode = mode;
    });
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('UserId') ?? '';
      final isar = Isar.getInstance();
      final entry = await isar?.entrys.where().idEqualTo(comicId).findFirst();
      if (entry == null) {
        throw 'This book is not available in the local database.';
      }
      if (!await Directory(entry.folderPath).exists()) {
        throw 'The downloaded comic folder could not be found:\n${entry.folderPath}';
      }

      final files = await Directory(entry.folderPath)
          .list(recursive: true, followLinks: false)
          .where((e) => e is File)
          .cast<File>()
          .toList();
      final pages = files
          .where((f) =>
              _imageExtensions.contains(p.extension(f.path).toLowerCase()))
          .toList();
      pages.sort((a, b) => compareNatural(
          p.relative(a.path, from: entry.folderPath).replaceAll('\\', '/'),
          p.relative(b.path, from: entry.folderPath).replaceAll('\\', '/')));

      if (pages.isEmpty) {
        throw 'No images were found inside this comic.';
      }

      final sourceExt = fileExtension(entry.path);
      final annotationFormat =
          (sourceExt == 'cbr' || sourceExt == 'rar') ? 'cbr' : 'cbz';
      final repository = BookAnnotationRepository(isar!);
      final annotations = await repository.listForBook(
        itemId: comicId,
        userId: userId,
        formats: const {'cbz', 'cbr'},
      );

      final initial = (widget.initialPage != null && widget.initialPage! > 0
              ? widget.initialPage! - 1
              : entry.pageNum)
          .clamp(0, pages.length - 1);
      if (!mounted) return;
      setState(() {
        _userId = userId;
        _annotationFormat = annotationFormat;
        _repository = repository;
        _annotations = annotations;
        _pages = pages.map((f) => f.path).toList();
        _currentIndex = initial;
        _pageController = PageController(initialPage: initial);
        _loading = false;
      });
      unawaited(_syncAnnotationsOnOpen());
      _precacheAround(initial);
      unawaited(_ensurePageSize(initial));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _ensurePageSize(int index) async {
    if (index < 0 || index >= _pages.length) return;
    if (_pageSizes.containsKey(index) || !_pageSizeLoading.add(index)) return;
    try {
      final bytes = await File(_pages[index]).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final frame = await codec.getNextFrame();
        final image = frame.image;
        final size = Size(image.width.toDouble(), image.height.toDouble());
        image.dispose();
        if (!mounted) return;
        setState(() => _pageSizes[index] = size);
      } finally {
        codec.dispose();
      }
    } catch (e) {
      logger.w('Could not read comic page size: $e');
    } finally {
      _pageSizeLoading.remove(index);
    }
  }

  void _precacheAround(int index) {
    if (!mounted) return;
    for (final offset in [-1, 1]) {
      final i = index + offset;
      if (i >= 0 && i < _pages.length) {
        precacheImage(FileImage(File(_pages[i])), context).catchError((_) {});
        unawaited(_ensurePageSize(i));
      }
    }
  }

  Future<void> _saveProgress(int index) async {
    final isar = Isar.getInstance();
    if (isar == null) return;
    final entry = await isar.entrys.where().idEqualTo(comicId).findFirst();
    if (entry == null) return;
    entry.pageNum = index;
    entry.progress = ((index + 1) / _pages.length) * 100;
    await isar.writeTxn(() async {
      await isar.entrys.put(entry);
    });
    unawaited(updatePagenum(entry.id, entry.pageNum));
    unawaited(ReadingSyncController.instance.onProgressChanged(
      itemId: comicId,
      percentage: entry.progress,
      currentPage: index,
      totalPages: _pages.length,
      isFinished: entry.progress >= 100,
    ));
  }

  void _applyPageViewState(int index) {
    if (!mounted) return;
    setState(() {
      _currentIndex = index;
      _scale = 1;
      _transformController.value = Matrix4.identity();
      _areaDragStart = null;
      _areaDragCurrent = null;
    });
  }

  void _commitPageChange(int index) {
    _saveProgress(index);
    _precacheAround(index);
    unawaited(_ensurePageSize(index));
  }

  void _onPageChanged(int index) {
    if (_pageTurnActive) return;
    _applyPageViewState(index);
    _commitPageChange(index);
  }

  Future<void> _preparePageForTransition(int target) async {
    if (target < 0 || target >= _pages.length || !mounted) return;
    unawaited(_ensurePageSize(target));
    try {
      await precacheImage(FileImage(File(_pages[target])), context)
          .timeout(const Duration(milliseconds: 260));
    } catch (_) {}
  }

  Future<void> _goTo(int index, {bool animate = true}) async {
    if (_isVertical || _pageController == null || _pages.isEmpty) return;
    if (_pageTurnActive || _pageTurnHostController.isAnimating) return;
    final target = index.clamp(0, _pages.length - 1);
    if (target == _currentIndex) return;

    final distance = (target - _currentIndex).abs();
    final mode = _pageTransitionMode;
    final canAnimate = animate &&
        mode != PageTransitionMode.disabled &&
        distance <= 3 &&
        _scale <= 1.01 &&
        !shouldReducePageMotion(context);
    if (!canAnimate) {
      _pageController!.jumpToPage(target);
      return;
    }

    await _preparePageForTransition(target);
    if (!mounted || _pageTurnActive) return;
    final oldIndex = _currentIndex;
    final forward = target > oldIndex;

    // Far jumps use a short slide; adjacent page steps use the configured
    // effect (3D turn or slide).
    final transitionMode = distance == 1
        ? mode
        : PageTransitionMode.slide;
    _pageTurnActive = true;
    _pendingTransitionTarget = target;
    var switched = false;
    try {
      final played = await _pageTurnHostController.play(
        mode: transitionMode,
        forward: forward,
        rtl: _isRtl,
        axis: Axis.horizontal,
        reduceMotion: shouldReducePageMotion(context),
        onPageSwitched: () async {
          switched = true;
          _pageController!.jumpToPage(target);
          _applyPageViewState(target);
          // Let the destination page paint underneath before the first frame
          // of the outgoing snapshot animation.
          await WidgetsBinding.instance.endOfFrame;
        },
        onCommitted: () {
          _pageTurnActive = false;
          _pendingTransitionTarget = null;
          _commitPageChange(target);
        },
      );
      if (!played) {
        _pageTurnActive = false;
        _pendingTransitionTarget = null;
        if (!switched) {
          _pageController!.jumpToPage(target);
        } else {
          _applyPageViewState(target);
          _commitPageChange(target);
        }
      }
    } catch (e) {
      logger.w('Page transition failed in comic reader: $e');
      _pageTurnActive = false;
      _pendingTransitionTarget = null;
      if (!switched) {
        _pageController?.jumpToPage(target);
      } else {
        _applyPageViewState(target);
        _commitPageChange(target);
      }
    }
  }

  void _next() => _goTo(_currentIndex + 1);

  void _previous() => _goTo(_currentIndex - 1);

  void _zoomBy(double factor) {
    final current = _transformController.value.getMaxScaleOnAxis();
    final target = (current * factor).clamp(1.0, 4.0);
    if (target == current) return;
    final size = MediaQuery.of(context).size;
    final center = Offset(size.width / 2, size.height / 2);
    final matrix = Matrix4.identity()
      ..translate(center.dx, center.dy)
      ..scale(target)
      ..translate(-center.dx, -center.dy);
    _transformController.value = matrix;
    setState(() => _scale = target);
  }

  void _resetZoom() {
    _transformController.value = Matrix4.identity();
    setState(() => _scale = 1.0);
  }

  Future<void> _toggleFullscreen() async {
    if (!isDesktopPlatform) return;
    final isFull = await windowManager.isFullScreen();
    await windowManager.setFullScreen(!isFull);
  }

  void _jumpAnnotation(int direction) {
    if (_annotations.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay anotaciones en este cómic')),
      );
      return;
    }
    final sorted = [..._annotations]..sort((a, b) {
        final pageCompare = a.page.compareTo(b.page);
        return pageCompare != 0
            ? pageCompare
            : a.createdAt.compareTo(b.createdAt);
      });
    final currentIndex = _lastJumpedAnnotationId == null
        ? -1
        : sorted.indexWhere((a) => a.id == _lastJumpedAnnotationId);
    final nextIndex = currentIndex < 0
        ? (direction > 0 ? 0 : sorted.length - 1)
        : (currentIndex + direction) % sorted.length;
    final annotation = sorted[nextIndex];
    _lastJumpedAnnotationId = annotation.id;
    final targetIndex = (annotation.page - 1).clamp(0, _pages.length - 1);
    if (_isVertical) {
      setState(() => _currentIndex = targetIndex);
    } else {
      unawaited(_goTo(targetIndex, animate: false));
    }
    final label = annotation.note.isNotEmpty ? annotation.note : '';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Anotación ${nextIndex + 1}/${sorted.length} · página ${annotation.page}${label.isEmpty ? '' : ': $label'}',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showShortcutsHelp() {
    showKeyboardShortcutsDialog(
      context,
      title: 'Atajos de teclado · Cómic',
      entries: const [
        ShortcutHelpEntry(
            keys: '← / → / A / D', action: 'Página anterior / siguiente'),
        ShortcutHelpEntry(
            keys: '↓ / ↑ / RePág / AvPág / Espacio',
            action: 'Página siguiente / anterior'),
        ShortcutHelpEntry(
            keys: 'Inicio / Fin', action: 'Primera / última página'),
        ShortcutHelpEntry(keys: 'F11', action: 'Pantalla completa'),
        ShortcutHelpEntry(
            keys: '+ / - / 0', action: 'Acercar / alejar / ajustar página'),
        ShortcutHelpEntry(keys: 'B', action: 'Marcador de página'),
        ShortcutHelpEntry(keys: 'N', action: 'Añadir nota a la página actual'),
        ShortcutHelpEntry(keys: 'Z', action: 'Resaltar una zona de la página'),
        ShortcutHelpEntry(
            keys: '[ / ]', action: 'Anotación anterior / siguiente'),
        ShortcutHelpEntry(keys: 'Escape', action: 'Cancelar selección de zona'),
        ShortcutHelpEntry(keys: '? / F1', action: 'Mostrar esta ayuda'),
      ],
    );
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (_annotatingArea) {
      if (key == LogicalKeyboardKey.escape) {
        _cancelAreaSelection();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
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
      unawaited(_addPageNote());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyZ) {
      _toggleAreaSelection();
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
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      _isRtl ? _next() : _previous();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.keyD) {
      _isRtl ? _previous() : _next();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyA) {
      _isRtl ? _next() : _previous();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.pageDown ||
        key == LogicalKeyboardKey.space) {
      _next();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.pageUp) {
      _previous();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.home) {
      _goTo(0, animate: false);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.end) {
      _goTo(_pages.length - 1, animate: false);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.equal ||
        key == LogicalKeyboardKey.add ||
        key == LogicalKeyboardKey.numpadAdd) {
      _zoomBy(1.25);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.minus ||
        key == LogicalKeyboardKey.numpadSubtract) {
      _zoomBy(0.8);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit0 || key == LogicalKeyboardKey.numpad0) {
      _resetZoom();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.f11) {
      _toggleFullscreen();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _onAudioPickerPressed() async {
    final result = await showAudioPicker(context);
    if (result != null && mounted) {
      setState(() => _audioPath = result);
    }
  }

  // ---------------------------------------------------------------------------
  // Annotations
  // ---------------------------------------------------------------------------

  String _newAnnotationId() => newAnnotationId();

  String _annotationKindLabel(BookAnnotation annotation) {
    switch (annotation.kind) {
      case AnnotationKind.bookmark:
        return 'Marcador';
      case AnnotationKind.note:
        return annotation.rects.isNotEmpty ? 'Nota en zona' : 'Nota';
      case AnnotationKind.highlight:
        return annotation.rects.isNotEmpty ? 'Zona resaltada' : 'Resaltado';
    }
  }

  IconData _annotationIcon(BookAnnotation annotation) {
    if (annotation.kind == AnnotationKind.bookmark) return Icons.bookmark;
    if (annotation.rects.isNotEmpty) return Icons.crop_free;
    return Icons.sticky_note_2_outlined;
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
    final page = _currentIndex + 1;
    final existing = _annotations
        .where((a) => a.page == page && a.kind == AnnotationKind.bookmark)
        .toList();
    if (existing.isNotEmpty) {
      for (final annotation in existing) {
        await _deleteAnnotation(annotation);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Marcador eliminado de la página $page')),
        );
      }
      return;
    }
    final now = DateTime.now().toUtc();
    await _saveAnnotation(BookAnnotation(
      id: _newAnnotationId(),
      itemId: comicId,
      userId: _userId,
      kind: AnnotationKind.bookmark,
      format: _annotationFormat,
      page: page,
      color: 0xFFFFC107,
      createdAt: now,
      updatedAt: now,
      dirty: true,
    ));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Marcador añadido en la página $page')),
      );
    }
  }

  Future<void> _addPageNote() async {
    final page = _currentIndex + 1;
    final draft = await _showAnnotationDraftDialog(
      title: 'Nueva nota (página $page)',
      showColors: false,
      requireNote: true,
    );
    if (draft == null || !mounted) return;
    final now = DateTime.now().toUtc();
    await _saveAnnotation(BookAnnotation(
      id: _newAnnotationId(),
      itemId: comicId,
      userId: _userId,
      kind: AnnotationKind.note,
      format: _annotationFormat,
      page: page,
      note: draft.note,
      color: kAnnotationColors.first,
      createdAt: now,
      updatedAt: now,
      dirty: true,
    ));
  }

  void _toggleAreaSelection() {
    if (_annotatingArea) {
      _cancelAreaSelection();
      return;
    }
    _resetZoom();
    setState(() {
      _annotatingArea = true;
      _areaDragStart = null;
      _areaDragCurrent = null;
    });
  }

  void _cancelAreaSelection() {
    if (!_annotatingArea) return;
    setState(() {
      _annotatingArea = false;
      _areaDragStart = null;
      _areaDragCurrent = null;
    });
  }

  Rect? _currentDragRect(Rect imageRect) {
    final start = _areaDragStart;
    final end = _areaDragCurrent;
    if (start == null || end == null) return null;
    final rect = Rect.fromPoints(start, end).intersect(imageRect);
    if (rect.width <= 0 || rect.height <= 0) return null;
    return rect;
  }

  Future<void> _finishAreaSelection(int index, Rect imageRect) async {
    final rect = _currentDragRect(imageRect);
    setState(() {
      _areaDragStart = null;
      _areaDragCurrent = null;
    });
    if (rect == null || rect.width < 10 || rect.height < 10) return;
    final normalized = normalizeRectWithin(rect, imageRect);
    if (normalized.isEmpty) return;
    if (!mounted) return;
    final draft = await _showAnnotationDraftDialog(
      title: 'Nueva zona (página ${index + 1})',
      showColors: true,
    );
    if (draft == null || !mounted) return;
    final now = DateTime.now().toUtc();
    await _saveAnnotation(BookAnnotation(
      id: _newAnnotationId(),
      itemId: comicId,
      userId: _userId,
      kind: draft.note.isEmpty ? AnnotationKind.highlight : AnnotationKind.note,
      format: _annotationFormat,
      page: index + 1,
      rects: normalized,
      note: draft.note,
      color: draft.color,
      createdAt: now,
      updatedAt: now,
      dirty: true,
    ));
    if (!mounted) return;
    setState(() => _annotatingArea = false);
  }

  Future<AnnotationDraft?> _showAnnotationDraftDialog({
    required String title,
    bool showColors = true,
    bool requireNote = false,
    int initialColor = 0xFFFFEB3B,
    String initialNote = '',
  }) async {
    if (_dialogOpen) return null;
    _dialogOpen = true;
    try {
      return await showAnnotationEditorDialog(
        context,
        title: title,
        initialColor: initialColor,
        initialNote: initialNote,
        showColors: showColors,
        requireNote: requireNote,
      );
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> _editAnnotation(BookAnnotation annotation) async {
    final draft = await _showAnnotationDraftDialog(
      title: 'Editar anotación',
      showColors: annotation.kind != AnnotationKind.bookmark,
      requireNote:
          annotation.kind == AnnotationKind.note && annotation.rects.isEmpty,
      initialColor: annotation.color,
      initialNote: annotation.note,
    );
    if (draft == null || !mounted) return;
    annotation
      ..color = draft.color
      ..note = draft.note;
    if (annotation.kind != AnnotationKind.bookmark) {
      if (annotation.rects.isNotEmpty) {
        annotation.kind =
            draft.note.isEmpty ? AnnotationKind.highlight : AnnotationKind.note;
      } else if (annotation.kind != AnnotationKind.note) {
        annotation.kind =
            draft.note.isEmpty ? AnnotationKind.highlight : AnnotationKind.note;
      }
    }
    await _saveAnnotation(annotation);
  }

  Future<void> _showAnnotationDetails(BookAnnotation annotation) async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    try {
      final action = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(_annotationKindLabel(annotation)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Página ${annotation.page}'),
                const SizedBox(height: 8),
                if (annotation.note.isNotEmpty)
                  Text(annotation.note)
                else
                  Text(
                    annotation.kind == AnnotationKind.bookmark
                        ? 'Marcador en esta página.'
                        : 'Sin nota.',
                    style: const TextStyle(color: Colors.grey),
                  ),
              ],
            ),
          ),
          actions: [
            if (annotation.note.isNotEmpty)
              TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: annotation.note));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Nota copiada')),
                    );
                  }
                },
                icon: const Icon(Icons.copy_outlined),
                label: const Text('Copiar'),
              ),
            TextButton.icon(
              key: const Key('annotationEditButton'),
              onPressed: () => Navigator.of(dialogContext).pop('edit'),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Editar'),
            ),
            TextButton.icon(
              key: const Key('annotationDeleteButton'),
              onPressed: () => Navigator.of(dialogContext).pop('delete'),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Eliminar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop('close'),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (action == 'edit') {
        _dialogOpen = false;
        await _editAnnotation(annotation);
      } else if (action == 'delete') {
        await _deleteAnnotation(annotation);
      }
    } finally {
      _dialogOpen = false;
    }
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final page = _currentIndex + 1;
    final bookmark = _annotations
        .where((a) => a.page == page && a.kind == AnnotationKind.bookmark)
        .toList();
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(title, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: bookmark.isEmpty ? 'Añadir marcador' : 'Quitar marcador',
            icon: Icon(
              bookmark.isEmpty ? Icons.bookmark_border : Icons.bookmark,
              color: bookmark.isEmpty ? null : Colors.amber,
            ),
            onPressed: _loading || _error != null ? null : _toggleBookmark,
          ),
          IconButton(
            tooltip: 'Añadir nota a esta página',
            icon: const Icon(Icons.sticky_note_2_outlined),
            onPressed: _loading || _error != null ? null : _addPageNote,
          ),
          IconButton(
            tooltip: _annotatingArea
                ? 'Cancelar selección de zona (Esc)'
                : 'Resaltar una zona de la página',
            icon: const Icon(Icons.crop_free),
            color: _annotatingArea ? Colors.yellowAccent : null,
            onPressed: _loading || _error != null ? null : _toggleAreaSelection,
          ),
          IconButton(
            tooltip: 'Anotaciones (${_annotations.length})',
            icon: const Icon(Icons.bookmarks_outlined),
            color: _showAnnotationsPanel && isWideAnnotationsLayout(context)
                ? Theme.of(context).colorScheme.primary
                : null,
            onPressed: _toggleAnnotationsPanel,
          ),
          if (isDesktopPlatform)
            IconButton(
              tooltip: 'Full screen (F11)',
              icon: const Icon(Icons.fullscreen),
              onPressed: _toggleFullscreen,
            ),
          IconButton(
            tooltip: 'Read-along audio',
            icon:
                Icon(_audioPath.isEmpty ? Icons.audiotrack : Icons.queue_music),
            onPressed: _onAudioPickerPressed,
          ),
          const SizedBox(width: 6),
        ],
        bottom: ReaderProgressBar(
          value: _pages.isNotEmpty ? (_currentIndex + 1) / _pages.length : 0,
          loading: _loading,
        ),
      ),
      body: _buildBody(loc),
    );
  }

  Widget _buildBody(AppLocalizations? loc) {
    if (_loading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            loc?.loadingComic ?? 'Cargando tu libro...',
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(color: Colors.white),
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
              const Icon(Icons.error_outline,
                  color: Colors.redAccent, size: 56),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 16),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(loc?.ok ?? 'OK'),
              ),
            ],
          ),
        ),
      );
    }

    return Focus(
      autofocus: true,
      onKeyEvent: _handleKey,
      child: Column(
        children: [
          if (_annotatingArea)
            Container(
              color: const Color(0xFF1F2937),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  const Icon(Icons.crop_free,
                      color: Colors.yellowAccent, size: 18),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Arrastra sobre la página para marcar una zona.',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                        foregroundColor: Colors.yellowAccent),
                    onPressed: _cancelAreaSelection,
                    child: const Text('Cancelar'),
                  ),
                ],
              ),
            ),
          if (_audioPath.isNotEmpty)
            Container(
              color: const Color(0xFF151821),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: AudioPlayerWidget(
                audioPath: _audioPath,
                isPlaying: false,
                progress: 0,
                onAudioPickerPressed: _onAudioPickerPressed,
              ),
            ),
          Expanded(
            child: Row(
              children: [
                Expanded(child: _isVertical ? _buildVertical() : _buildPaged()),
                if (_showAnnotationsPanel &&
                    isWideAnnotationsLayout(context)) ...[
                  const VerticalDivider(width: 1),
                  SizedBox(width: 340, child: _buildAnnotationsSidePanel()),
                ],
              ],
            ),
          ),
          if (!_isVertical) _buildControls(loc),
        ],
      ),
    );
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    if (_pageTurnActive || _annotatingArea || _scale > 1.01) return;
    final delta =
        event.scrollDelta.dy != 0 ? event.scrollDelta.dy : event.scrollDelta.dx;
    if (delta == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (resolved) {
      final scroll = resolved as PointerScrollEvent;
      final wheelDelta = scroll.scrollDelta.dy != 0
          ? scroll.scrollDelta.dy
          : scroll.scrollDelta.dx;
      if (wheelDelta == 0) return;
      final now = DateTime.now();
      if (_lastWheelTurnAt != null &&
          now.difference(_lastWheelTurnAt!) <
              const Duration(milliseconds: 320)) {
        return;
      }
      _lastWheelTurnAt = now;
      if (wheelDelta > 0) {
        _next();
      } else {
        _previous();
      }
    });
  }

  Widget _buildPaged() {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerSignal: _onPointerSignal,
      child: Stack(
        children: [
          PageTurnHost(
            controller: _pageTurnHostController,
            child: PageView.builder(
              controller: _pageController,
              reverse: _isRtl,
              physics: _annotatingArea
                  ? const NeverScrollableScrollPhysics()
                  : null,
              itemCount: _pages.length,
              onPageChanged: _onPageChanged,
              itemBuilder: (context, index) {
                final active = index == _currentIndex;
                return InteractiveViewer(
                  transformationController:
                      active ? _transformController : null,
                  minScale: 1,
                  maxScale: 4,
                  panEnabled: active && !_annotatingArea && _scale > 1.01,
                  scaleEnabled: !_annotatingArea,
                  boundaryMargin: const EdgeInsets.all(120),
                  onInteractionUpdate: active
                      ? (_) {
                          final scale =
                              _transformController.value.getMaxScaleOnAxis();
                          if ((scale - _scale).abs() > 0.02) {
                            setState(() => _scale = scale);
                          }
                        }
                      : null,
                  child: SizedBox.expand(
                      child: _buildPageContent(index, vertical: false)),
                );
              },
            ),
          ),
          // Click zones for turning pages (automatically hidden when zoomed or
          // while selecting an area).
          if (_scale <= 1.01 && !_annotatingArea) ...[
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 64,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _isRtl ? _next : _previous,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 150),
                      opacity: _currentIndex > 0 ? 0.55 : 0.0,
                      child: Container(
                        margin: const EdgeInsets.only(left: 10),
                        padding: const EdgeInsets.all(7),
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _isRtl
                              ? Icons.chevron_right_rounded
                              : Icons.chevron_left_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: 64,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _isRtl ? _previous : _next,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 150),
                      opacity: _currentIndex < _pages.length - 1 ? 0.55 : 0.0,
                      child: Container(
                        margin: const EdgeInsets.only(right: 10),
                        padding: const EdgeInsets.all(7),
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _isRtl
                              ? Icons.chevron_left_rounded
                              : Icons.chevron_right_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVertical() {
    return InteractiveViewer(
      transformationController: _transformController,
      minScale: 1,
      maxScale: 4,
      panEnabled: !_annotatingArea,
      scaleEnabled: !_annotatingArea,
      boundaryMargin: const EdgeInsets.all(80),
      child: SingleChildScrollView(
        physics: _annotatingArea ? const NeverScrollableScrollPhysics() : null,
        child: Column(
          children: [
            for (var i = 0; i < _pages.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: _buildPageContent(i, vertical: true),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPageContent(int index, {required bool vertical}) {
    final size = _pageSizes[index];
    if (size == null) {
      unawaited(_ensurePageSize(index));
      final image = Image.file(
        File(_pages[index]),
        fit: vertical ? BoxFit.fitWidth : BoxFit.contain,
        width: vertical ? double.infinity : null,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        errorBuilder: (context, error, stackTrace) => const Center(
          child: Icon(Icons.broken_image_outlined,
              color: Colors.white38, size: 64),
        ),
      );
      return vertical ? image : SizedBox.expand(child: image);
    }
    if (vertical) {
      return AspectRatio(
        aspectRatio: size.width / size.height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final boxSize = constraints.biggest;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: !_annotatingArea && index != _currentIndex
                  ? () => setState(() => _currentIndex = index)
                  : null,
              child: _buildPageStack(
                index,
                boxSize: boxSize,
                imageRect: Offset.zero & boxSize,
                vertical: true,
              ),
            );
          },
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final boxSize = constraints.biggest;
        final imageRect = fittedImageRect(size, boxSize);
        return _buildPageStack(
          index,
          boxSize: boxSize,
          imageRect: imageRect,
          vertical: false,
        );
      },
    );
  }

  Widget _buildPageStack(
    int index, {
    required Size boxSize,
    required Rect imageRect,
    required bool vertical,
  }) {
    final pageNumber = index + 1;
    final pageAnnotations =
        _annotations.where((a) => a.page == pageNumber).toList();
    final bookmarks = pageAnnotations
        .where((a) => a.kind == AnnotationKind.bookmark && a.rects.isEmpty)
        .toList();
    final pageNotes = pageAnnotations
        .where((a) =>
            a.kind == AnnotationKind.note &&
            a.rects.isEmpty &&
            a.note.isNotEmpty)
        .toList();

    final overlays = <Widget>[];
    for (final annotation in pageAnnotations) {
      if (annotation.rects.length < 4) continue;
      final color = Color(annotation.color);
      for (var offset = 0; offset + 3 < annotation.rects.length; offset += 4) {
        final rect = normalizedRectAt(
          annotation.rects,
          offset,
          pageRect: imageRect,
        );
        if (rect.isEmpty) continue;
        overlays.add(Positioned.fromRect(
          rect: rect,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _annotatingArea
                ? null
                : () => _showAnnotationDetails(annotation),
            child: MouseRegion(
              cursor: _annotatingArea
                  ? SystemMouseCursors.precise
                  : SystemMouseCursors.click,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color.withOpacity(0.22),
                  border: Border.all(color: color, width: 2),
                ),
              ),
            ),
          ),
        ));
      }
    }

    final badges = <Widget>[];
    if (bookmarks.isNotEmpty) {
      badges.add(_buildBadge(
        icon: Icons.bookmark,
        color: Colors.amber,
        onTap: () => _showAnnotationDetails(bookmarks.first),
      ));
    }
    if (pageNotes.isNotEmpty) {
      badges.add(_buildBadge(
        icon: Icons.sticky_note_2,
        color: Colors.lightBlueAccent,
        onTap: _openAnnotationsPanel,
      ));
    }

    final showSelection =
        _annotatingArea && (vertical || index == _currentIndex);
    final dragRect = showSelection ? _currentDragRect(imageRect) : null;

    return Stack(
      fit: StackFit.expand,
      children: [
        Image.file(
          File(_pages[index]),
          fit: vertical ? BoxFit.fill : BoxFit.contain,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          errorBuilder: (context, error, stackTrace) => const Center(
            child: Icon(Icons.broken_image_outlined,
                color: Colors.white38, size: 64),
          ),
        ),
        ...overlays,
        if (badges.isNotEmpty && imageRect.width > 0 && imageRect.height > 0)
          Positioned(
            top: imageRect.top + 8,
            right: math.max(0.0, boxSize.width - imageRect.right + 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: badges),
          ),
        if (showSelection)
          Positioned.fill(
            // Keep the gesture detector at a stable Stack slot while the drag
            // rectangle appears/disappears; otherwise its recognizer would be
            // recreated mid-drag and stop receiving updates.
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanStart: (details) {
                      setState(() {
                        _areaDragStart = details.localPosition;
                        _areaDragCurrent = details.localPosition;
                      });
                    },
                    onPanUpdate: (details) {
                      setState(() => _areaDragCurrent = details.localPosition);
                    },
                    onPanEnd: (_) => _finishAreaSelection(index, imageRect),
                    child: MouseRegion(
                      cursor: SystemMouseCursors.precise,
                      child: const ColoredBox(color: Colors.transparent),
                    ),
                  ),
                ),
                if (dragRect != null)
                  Positioned.fromRect(
                    rect: dragRect,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.yellow.withOpacity(0.25),
                          border:
                              Border.all(color: Colors.yellowAccent, width: 2),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildBadge({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Material(
        color: Colors.black54,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(icon, color: color, size: 18),
          ),
        ),
      ),
    );
  }

  void _jumpFromPanel(BookAnnotation annotation) {
    _lastJumpedAnnotationId = annotation.id;
    final targetIndex = (annotation.page - 1).clamp(0, _pages.length - 1);
    if (_isVertical) {
      setState(() => _currentIndex = targetIndex);
    } else {
      unawaited(_goTo(targetIndex, animate: false));
    }
  }

  Widget _buildAnnotationsSidePanel() {
    return AnnotationsPanel(
      annotations: _annotations,
      showPage: true,
      sortByPage: true,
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
      showPage: true,
      sortByPage: true,
      onJump: _jumpFromPanel,
      onEdit: (annotation) => unawaited(_editAnnotation(annotation)),
      onDelete: (annotation) => unawaited(_deleteAnnotation(annotation)),
    );
  }

  void _openAnnotationsPanel() {
    if (isWideAnnotationsLayout(context)) {
      setState(() => _showAnnotationsPanel = true);
    } else {
      unawaited(_showAnnotationsSheet());
    }
  }

  void _toggleAnnotationsPanel() {
    if (isWideAnnotationsLayout(context)) {
      setState(() => _showAnnotationsPanel = !_showAnnotationsPanel);
    } else {
      unawaited(_showAnnotationsSheet());
    }
  }

  Widget _buildControls(AppLocalizations? loc) {
    final canSlide = _pages.length > 1;
    return Container(
      color: const Color(0xFF101218),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            IconButton(
              tooltip: 'Previous page (←)',
              color: Colors.white,
              icon: Icon(_isRtl ? Icons.chevron_right : Icons.chevron_left),
              onPressed: _currentIndex > 0 ? _previous : null,
            ),
            Text(
              '${_currentIndex + 1} / ${_pages.length}',
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Slider(
                value: _currentIndex.toDouble(),
                min: 0,
                max: math.max(1, _pages.length - 1).toDouble(),
                onChanged: canSlide
                    ? (value) => _goTo(value.round(), animate: false)
                    : null,
              ),
            ),
            IconButton(
              tooltip: 'Zoom out (-)',
              color: Colors.white,
              icon: const Icon(Icons.zoom_out),
              onPressed: _scale > 1.01 ? () => _zoomBy(0.8) : null,
            ),
            Text(
              '${(_scale * 100).round()}%',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
            IconButton(
              tooltip: 'Zoom in (+)',
              color: Colors.white,
              icon: const Icon(Icons.zoom_in),
              onPressed: () => _zoomBy(1.25),
            ),
            IconButton(
              tooltip: 'Fit page (0)',
              color: Colors.white,
              icon: const Icon(Icons.fit_screen_outlined),
              onPressed: _scale > 1.01 ? _resetZoom : null,
            ),
            IconButton(
              tooltip: 'Next page (→)',
              color: Colors.white,
              icon: Icon(_isRtl ? Icons.chevron_left : Icons.chevron_right),
              onPressed: _currentIndex < _pages.length - 1 ? _next : null,
            ),
          ],
        ),
      ),
    );
  }
}
