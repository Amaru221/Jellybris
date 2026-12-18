// PDF reader powered by pdfrx (PDFium). Zoom, pan, page jump, full-text
// search, text selection, highlights/notes and keyboard shortcuts.
//
// Highlights and notes are persisted as BookAnnotation entries in Isar with
// normalized selection rectangles per page so they stay correct at any zoom.

import 'dart:async';
import 'dart:math' as math;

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
import 'package:jellybris/services/reading_lookup_service.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/services/tts_service.dart';
import 'package:jellybris/utils/annotation_id.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/utils/page_transition.dart';
import 'package:jellybris/utils/pdf_annotation_utils.dart';
import 'package:jellybris/utils/tts_text_highlight.dart';
import 'package:jellybris/variables.dart';
import 'package:jellybris/widgets/AudioPlayerWidget.dart';
import 'package:jellybris/widgets/annotation_editor_dialog.dart';
import 'package:jellybris/widgets/annotation_sync_banner.dart';
import 'package:jellybris/widgets/annotations_panel.dart';
import 'package:jellybris/widgets/lookup_dialog.dart';
import 'package:jellybris/widgets/page_turn_transition.dart';
import 'package:jellybris/widgets/reader_progress_bar.dart';
import 'package:jellybris/widgets/shortcuts_help_dialog.dart';
import 'package:jellybris/widgets/tts_panel.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/legacy.dart';

class PdfReader extends StatefulWidget {
  final String comicId;
  final String title;
  final int? initialPage;

  const PdfReader({
    super.key,
    required this.comicId,
    required this.title,
    this.initialPage,
  });

  @override
  State<PdfReader> createState() => _PdfReaderState();
}

class _PdfReaderState extends State<PdfReader> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final PdfViewerController _controller = PdfViewerController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  late final PdfTextSearcher _searcher;
  late final List<PdfViewerPagePaintCallback> _pagePaintCallbacks;
  late final PdfTextSelectionParams _textSelectionParams;

  bool _loading = true;
  bool _viewerReady = false;
  int _reloadTick = 0;
  String? _error;
  String _path = '';
  String _userId = '';
  String _direction = 'ltr';
  String _audioPath = '';
  int _initialPage = 1;
  int _page = 1;
  int _totalPages = 0;
  bool _hasSelection = false;
  bool _dialogOpen = false;
  bool _showSearch = false;
  bool _showAnnotationsPanel = false;
  DateTime? _lastWheelTurnAt;
  String _searchQuery = '';
  String? _lastJumpedAnnotationId;
  BookAnnotationRepository? _repository;
  List<BookAnnotation> _annotations = [];
  int _lastAnnotationSyncGeneration = 0;
  final TtsController _ttsController = TtsController();
  final Map<int, PdfPageRawText?> _pdfRawTextCache = {};
  String _lastTtsHighlightKey = '';
  int _ttsHighlightPage = 0;
  List<double> _ttsHighlightRects = const [];
  final PageTurnHostController _pageTurnHostController =
      PageTurnHostController();
  PageTransitionMode _pageTransitionMode = PageTransitionMode.pageTurn;
  bool _pageTransitionActive = false;
  int? _pendingTransitionTarget;
  bool _ttsAutoPageTurn = false;

  late PdfPageLayoutStrategy _layoutStrategy;
  PdfPaging? _paging;

  bool get _isVertical => _direction == 'vertical';
  bool get _isRtl => _direction == 'rtl';

  @override
  void initState() {
    super.initState();
    _lastAnnotationSyncGeneration =
        AnnotationSyncController.instance.syncGeneration;
    AnnotationSyncController.instance.addListener(_onAnnotationSyncChanged);
    _ttsController.addListener(_onTtsChanged);
    _layoutStrategy = const SequentialPagesLayout(fitMode: PdfFitMode.fit);
    _searcher = PdfTextSearcher(_controller);
    _searcher.addListener(_onSearchChanged);
    _pagePaintCallbacks = [_searcher.pageTextMatchPaintCallback];
    _textSelectionParams = PdfTextSelectionParams(
      onTextSelectionChange: _onSelectionChanged,
    );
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
      formats: const {'pdf'},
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
      final prefs = await SharedPreferences.getInstance();
      unawaited(_ttsController.applyPreferences(prefs));
      final readerSettings = await ReaderSettingsController.instance
          .resolveSettingsForBook(prefs, widget.comicId);
      _direction = readerSettings.readingDirection.toLowerCase();
      _pageTransitionMode = parsePageTransitionMode(
          prefs.getString(pageTransitionPreference));
      _userId = prefs.getString('UserId') ?? '';
      if (_isVertical) {
        _layoutStrategy = const SequentialPagesLayout(fitMode: PdfFitMode.fit);
        _paging = null;
      } else {
        _layoutStrategy = const SequentialPagesLayout(
          scrollDirection: Axis.horizontal,
          fitMode: PdfFitMode.fit,
        );
        _paging = const PdfPaging();
      }
      final isar = Isar.getInstance();
      final entry =
          await isar?.entrys.where().idEqualTo(widget.comicId).findFirst();
      if (entry == null) throw 'This book is not in the local database.';
      final path = entry.filePath;
      if (path.isEmpty) throw 'The PDF file path is missing.';
      _initialPage = (widget.initialPage != null && widget.initialPage! > 0)
          ? widget.initialPage!
          : (entry.pageNum < 1 ? 1 : entry.pageNum);
      _page = _initialPage;
      final repository = BookAnnotationRepository(isar!);
      final annotations = await repository.listForBook(
        itemId: widget.comicId,
        userId: _userId,
        formats: const {'pdf'},
      );
      if (!mounted) return;
      setState(() {
        _path = path;
        _repository = repository;
        _annotations = annotations;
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
    final pendingTarget = _pendingTransitionTarget;
    if (pendingTarget != null) {
      unawaited(_savePage(pendingTarget));
    }
    _pageTransitionActive = false;
    _pendingTransitionTarget = null;
    _ttsController.removeListener(_onTtsChanged);
    _ttsController.dispose();
    _searcher.removeListener(_onSearchChanged);
    _searcher.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Page tracking
  // ---------------------------------------------------------------------------

  Future<void> _savePage(int page) async {
    final isar = Isar.getInstance();
    if (isar == null) return;
    final entry =
        await isar.entrys.where().idEqualTo(widget.comicId).findFirst();
    if (entry == null) return;
    entry.pageNum = page;
    if (_totalPages > 0) {
      entry.progress = (page / _totalPages) * 100;
    }
    await isar.writeTxn(() async {
      await isar.entrys.put(entry);
    });
    unawaited(updatePagenum(entry.id, entry.pageNum));
    unawaited(ReadingSyncController.instance.onProgressChanged(
      itemId: widget.comicId,
      percentage: entry.progress,
      currentPage: page,
      totalPages: _totalPages,
      isFinished: entry.progress >= 100,
    ));
  }

  void _prefetchPdfRawAround(int page) {
    unawaited(_loadPdfRawText(page + 1));
    if (page > 1) unawaited(_loadPdfRawText(page - 1));
  }

  void _onPageChanged(int? pageNumber) {
    if (pageNumber == null || !mounted) return;
    if (_pageTransitionActive) return;
    if (pageNumber != _page) {
      setState(() => _page = pageNumber);
      _savePage(pageNumber);
      _prefetchPdfRawAround(pageNumber);
    }
  }

  void _commitPage(int page) {
    if (!mounted || page == _page) return;
    setState(() => _page = page);
    _savePage(page);
    _prefetchPdfRawAround(page);
  }

  Future<void> _jumpToPageWithoutAnimation(int target) async {
    await _controller.goToPage(pageNumber: target);
    if (mounted && _page != target) {
      _commitPage(target);
    }
  }

  Future<void> _goTo(int page, {bool fast = false}) async {
    if (!_viewerReady || _totalPages <= 0) return;
    final target = page.clamp(1, _totalPages);
    if (target == _page) return;
    if (_pageTransitionActive || _pageTurnHostController.isAnimating) return;

    final distance = (target - _page).abs();
    final mode = _pageTransitionMode;
    final zoomed = _controller.isReady && _controller.currentZoom > 1.02;
    final canAnimate = mode != PageTransitionMode.disabled &&
        !_isVertical &&
        distance <= 3 &&
        !zoomed &&
        !shouldReducePageMotion(context);
    if (!canAnimate) {
      await _jumpToPageWithoutAnimation(target);
      return;
    }

    // Warm the destination page text/cache before starting the transition.
    await _loadPdfRawText(target);
    if (!mounted || _pageTransitionActive) return;
    final oldPage = _page;
    final forward = target > oldPage;
    final transitionMode =
        distance == 1 ? mode : PageTransitionMode.slide;
    final useFast = fast || _ttsAutoPageTurn;
    _pageTransitionActive = true;
    _pendingTransitionTarget = target;
    var switched = false;
    try {
      final played = await _pageTurnHostController.play(
        mode: transitionMode,
        forward: forward,
        rtl: _isRtl,
        fast: useFast,
        reduceMotion: shouldReducePageMotion(context),
        onPageSwitched: () async {
          await _controller.goToPage(pageNumber: target);
          switched = true;
          await WidgetsBinding.instance.endOfFrame;
        },
        onCommitted: () {
          _pageTransitionActive = false;
          _pendingTransitionTarget = null;
          _commitPage(target);
        },
      );
      if (!played) {
        _pageTransitionActive = false;
        _pendingTransitionTarget = null;
        if (!switched) {
          await _jumpToPageWithoutAnimation(target);
        } else {
          _commitPage(target);
        }
      }
    } catch (e) {
      logger.w('Page transition failed in PDF reader: $e');
      _pageTransitionActive = false;
      _pendingTransitionTarget = null;
      if (!switched) {
        await _jumpToPageWithoutAnimation(target);
      } else {
        _commitPage(target);
      }
    }
  }

  void _next() {
    if (_totalPages == 0 || _page >= _totalPages) return;
    _goTo(_page + 1);
  }

  void _previous() {
    if (_page <= 1) return;
    _goTo(_page - 1);
  }

  Future<void> _showGoToPageDialog() async {
    if (_totalPages <= 0) return;
    final input = TextEditingController(text: '$_page');
    final result = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ir a la página'),
        content: TextField(
          controller: input,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            hintText: '1 – $_totalPages',
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (value) =>
              Navigator.of(dialogContext).pop(int.tryParse(value)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(int.tryParse(input.text)),
            child: const Text('Ir'),
          ),
        ],
      ),
    );
    input.dispose();
    if (result != null && mounted) {
      await _goTo(result);
    }
  }

  // ---------------------------------------------------------------------------
  // Zoom and full screen
  // ---------------------------------------------------------------------------

  void _zoomIn() {
    if (_pageTransitionActive || !_viewerReady || !_controller.isReady) return;
    final target = _controller.getNextZoom(loop: false);
    if (target <= _controller.currentZoom + 0.001) return;
    _controller.setZoom(_viewerCenter, target);
  }

  void _zoomOut() {
    if (_pageTransitionActive || !_viewerReady || !_controller.isReady) return;
    final target = _controller.getPreviousZoom(loop: false);
    if (target >= _controller.currentZoom - 0.001) return;
    _controller.setZoom(_viewerCenter, target);
  }

  void _resetZoom() {
    if (_pageTransitionActive || !_viewerReady || !_controller.isReady) return;
    final target = _controller.alternativeFitScale ?? _controller.coverScale;
    _controller.setZoom(_viewerCenter, target);
  }

  Offset get _viewerCenter => _controller.viewSize.center(Offset.zero);

  Future<void> _toggleFullscreen() async {
    if (!isDesktopPlatform) return;
    final isFull = await windowManager.isFullScreen();
    await windowManager.setFullScreen(!isFull);
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (_searchFocus.hasFocus) {
      if (key == LogicalKeyboardKey.escape) {
        _closeSearch();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    final ctrl = HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    if (ctrl && key == LogicalKeyboardKey.keyF) {
      _openSearch();
      return KeyEventResult.handled;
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
    if (key == LogicalKeyboardKey.bracketLeft) {
      _jumpAnnotation(-1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.bracketRight) {
      _jumpAnnotation(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape && _showSearch) {
      _closeSearch();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      _isRtl ? _next() : _previous();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      _isRtl ? _previous() : _next();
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
      _goTo(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.end && _totalPages > 0) {
      _goTo(_totalPages);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.equal ||
        key == LogicalKeyboardKey.numpadAdd) {
      _zoomIn();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.minus ||
        key == LogicalKeyboardKey.numpadSubtract) {
      _zoomOut();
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
    if (result != null && mounted) setState(() => _audioPath = result);
  }

  Future<String> _pdfSelectionText(PdfTextSelectionDelegate delegate) async {
    try {
      var text = (await delegate.getSelectedText()).trim();
      if (text.isEmpty) {
        final ranges = await delegate.getSelectedTextRanges();
        text = ranges.map((r) => r.text.trim()).join(' ').trim();
      }
      return text;
    } catch (e) {
      logger.w('Could not read PDF selection text: $e');
      return '';
    }
  }

  Future<void> _speakPdfSelection(PdfTextSelectionDelegate delegate) async {
    final text = await _pdfSelectionText(delegate);
    if (text.isEmpty || !mounted) return;
    await speakTextWithFeedback(
      context,
      _ttsController,
      text,
      title: 'Texto seleccionado',
    );
  }

  Future<void> _lookupPdfSelection(
      PdfTextSelectionDelegate delegate, LookupAction action) async {
    final text = await _pdfSelectionText(delegate);
    if (text.isEmpty || !mounted) return;
    await showLookupDialog(
      context,
      action: action,
      query: text,
    );
  }

  Future<PdfPageRawText?> _loadPdfRawText(int pageNumber) async {
    if (_pdfRawTextCache.containsKey(pageNumber)) {
      return _pdfRawTextCache[pageNumber];
    }
    try {
      final pages = _controller.pages;
      if (pageNumber < 1 || pageNumber > pages.length) return null;
      final raw = await pages[pageNumber - 1].loadText();
      _pdfRawTextCache[pageNumber] = raw;
      return raw;
    } catch (e) {
      logger.w('Could not extract PDF page text: $e');
      _pdfRawTextCache[pageNumber] = null;
      return null;
    }
  }

  Future<String> _pdfPageText(int pageNumber) async {
    final raw = await _loadPdfRawText(pageNumber);
    return (raw?.fullText ?? '').trim();
  }

  void _onTtsChanged() {
    if (!mounted) return;
    final controller = _ttsController;
    if (!controller.isActive || controller.currentUtterance == null) {
      if (_lastTtsHighlightKey.isNotEmpty) {
        _lastTtsHighlightKey = '';
        if (_ttsHighlightRects.isNotEmpty || _ttsHighlightPage != 0) {
          setState(() {
            _ttsHighlightPage = 0;
            _ttsHighlightRects = const [];
          });
        }
      }
      return;
    }
    final utterance = controller.currentUtterance!;
    final key =
        '${controller.currentTitle}|${utterance.sentenceIndex}|${utterance.sentenceText}';
    if (key == _lastTtsHighlightKey) return;
    _lastTtsHighlightKey = key;
    unawaited(_updatePdfTtsHighlight(key, utterance.sentenceText));
  }

  Future<void> _updatePdfTtsHighlight(String key, String sentence) async {
    final target = sentence.trim();
    final total = _totalPages;
    if (target.isEmpty || total <= 0) return;
    final order = <int>[
      for (var page = _page; page <= total; page++) page,
      for (var page = 1; page < _page; page++) page,
    ];
    for (final pageNumber in order) {
      if (!mounted || _lastTtsHighlightKey != key) return;
      final raw = await _loadPdfRawText(pageNumber);
      if (raw == null || raw.fullText.isEmpty) continue;
      final match = findNormalizedTextMatch(raw.fullText, target);
      if (match == null) continue;
      final pages = _controller.pages;
      if (pageNumber < 1 || pageNumber > pages.length) continue;
      final page = pages[pageNumber - 1];
      final boxes = <PdfCharBox>[];
      for (final rect in raw.charRects) {
        boxes.add((
          left: rect.left,
          top: rect.top,
          right: rect.right,
          bottom: rect.bottom,
        ));
      }
      final rects = buildHighlightRectsFromCharBoxes(
        boxes: boxes,
        start: match.start,
        end: match.end,
        pageWidth: page.width,
        pageHeight: page.height,
      );
      if (rects.isEmpty) continue;
      if (!mounted || _lastTtsHighlightKey != key) return;
      if (pageNumber != _page) {
        _ttsAutoPageTurn = true;
        try {
          await _goTo(pageNumber);
        } finally {
          _ttsAutoPageTurn = false;
        }
        if (!mounted || _lastTtsHighlightKey != key) return;
      }
      setState(() {
        _ttsHighlightPage = pageNumber;
        _ttsHighlightRects = rects;
      });
      return;
    }
  }

  Future<List<TtsSegment>> _buildTtsSegments() async {
    final segments = <TtsSegment>[];
    if (_hasSelection && _viewerReady) {
      final selected =
          await _pdfSelectionText(_controller.textSelectionDelegate);
      if (selected.isNotEmpty) {
        segments.add(TtsSegment(
          title: 'Texto seleccionado',
          loadText: () async => selected,
        ));
      }
    }
    for (var page = 1; page <= _totalPages; page++) {
      final pageNumber = page;
      segments.add(TtsSegment(
        title: 'Página $pageNumber',
        loadText: () => _pdfPageText(pageNumber),
        onActivate: () => _goTo(pageNumber),
      ));
    }
    return segments;
  }

  Future<void> _openTtsPanel() async {
    final segments = await _buildTtsSegments();
    if (!mounted) return;
    await showTtsPanel(
      context,
      controller: _ttsController,
      segments: segments,
    );
  }

  // ---------------------------------------------------------------------------
  // Search
  // ---------------------------------------------------------------------------

  void _openSearch() {
    if (!mounted) return;
    setState(() => _showSearch = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void _closeSearch() {
    _searchController.clear();
    _searchQuery = '';
    _searcher.resetTextSearch();
    _searchFocus.unfocus();
    if (mounted) setState(() => _showSearch = false);
  }

  void _onSearchQueryChanged(String value) {
    _searchQuery = value.trim();
    if (!_viewerReady) {
      setState(() {});
      return;
    }
    if (_searchQuery.isEmpty) {
      _searcher.resetTextSearch();
    } else {
      _searcher.startTextSearch(_searchQuery);
    }
    setState(() {});
  }

  void _onSearchChanged() {
    if (mounted) setState(() {});
  }

  String _searchStatusLabel() {
    if (_searchQuery.isEmpty) return '';
    final matches = _searcher.matches;
    if (matches.isEmpty) {
      return _searcher.isSearching ? 'Buscando…' : 'Sin resultados';
    }
    if (_searcher.isSearching && _searcher.currentIndex == null) {
      return 'Buscando…';
    }
    final index = (_searcher.currentIndex ?? 0) + 1;
    return '$index / ${matches.length}${_searcher.isSearching ? '+' : ''}';
  }

  Widget _buildSearchBar(ThemeData theme) {
    final matches = _searcher.matches;
    final busy = _searcher.isSearching;
    return Material(
      color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocus,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'Buscar en el PDF',
                  prefixIcon: Icon(Icons.search, size: 20),
                  border: OutlineInputBorder(),
                ),
                onChanged: _onSearchQueryChanged,
                onSubmitted: (_) => _searcher.goToNextMatch(),
              ),
            ),
            const SizedBox(width: 10),
            if (_searchQuery.isNotEmpty)
              Text(
                _searchStatusLabel(),
                style: theme.textTheme.bodySmall,
              ),
            if (busy)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            IconButton(
              tooltip: 'Resultado anterior',
              icon: const Icon(Icons.keyboard_arrow_up),
              onPressed:
                  matches.isEmpty ? null : () => _searcher.goToPrevMatch(),
            ),
            IconButton(
              tooltip: 'Resultado siguiente',
              icon: const Icon(Icons.keyboard_arrow_down),
              onPressed:
                  matches.isEmpty ? null : () => _searcher.goToNextMatch(),
            ),
            IconButton(
              tooltip: 'Cerrar búsqueda',
              icon: const Icon(Icons.close),
              onPressed: _closeSearch,
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Selection and annotations
  // ---------------------------------------------------------------------------

  void _onSelectionChanged(PdfTextSelection selection) {
    final hasSelection = selection.hasSelectedText;
    if (hasSelection != _hasSelection && mounted) {
      setState(() => _hasSelection = hasSelection);
    }
  }

  String _newAnnotationId() => newAnnotationId();

  String _annotationKindLabel(BookAnnotation annotation) {
    switch (annotation.kind) {
      case AnnotationKind.bookmark:
        return 'Marcador';
      case AnnotationKind.note:
        return annotation.rects.isNotEmpty ? 'Nota' : 'Nota';
      case AnnotationKind.highlight:
        return annotation.rects.isNotEmpty ? 'Subrayado' : 'Resaltado';
    }
  }

  IconData _annotationIcon(BookAnnotation annotation) {
    if (annotation.kind == AnnotationKind.bookmark) return Icons.bookmark;
    if (annotation.kind == AnnotationKind.note) {
      return annotation.rects.isNotEmpty
          ? Icons.edit_note
          : Icons.sticky_note_2_outlined;
    }
    return annotation.rects.isNotEmpty ? Icons.border_color : Icons.highlight;
  }

  String _colorName(int color) {
    switch (color) {
      case 0xFFFFEB3B:
        return 'amarillo';
      case 0xFFA5D6A7:
        return 'verde';
      case 0xFF90CAF9:
        return 'azul';
      case 0xFFF48FB1:
        return 'rosa';
      default:
        return 'color';
    }
  }

  void _customizeContextMenuItems(
    PdfViewerContextMenuBuilderParams params,
    List<ContextMenuButtonItem> items,
  ) {
    if (!params.isTextSelectionEnabled ||
        params.contextMenuFor != PdfViewerPart.selectedText) {
      return;
    }
    for (final color in kAnnotationColors) {
      items.add(ContextMenuButtonItem(
        label: 'Resaltar (${_colorName(color)})',
        onPressed: () {
          params.dismissContextMenu();
          unawaited(_createAnnotationFromSelection(
            params.textSelectionDelegate,
            colorOverride: color,
            withNote: false,
          ));
        },
      ));
    }
    items.add(ContextMenuButtonItem(
      label: 'Añadir nota',
      onPressed: () {
        params.dismissContextMenu();
        unawaited(_createAnnotationFromSelection(
          params.textSelectionDelegate,
          withNote: true,
        ));
      },
    ));
    items.add(ContextMenuButtonItem(
      label: 'Leer en voz alta',
      onPressed: () {
        params.dismissContextMenu();
        unawaited(_speakPdfSelection(params.textSelectionDelegate));
      },
    ));
    for (final action in lookupSelectionActions) {
      items.add(ContextMenuButtonItem(
        label: action.label,
        onPressed: () {
          params.dismissContextMenu();
          unawaited(_lookupPdfSelection(params.textSelectionDelegate, action));
        },
      ));
    }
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

  Future<void> _updateAnnotationColor(
      BookAnnotation annotation, int color) async {
    annotation.color = color;
    final repository = _repository;
    if (repository != null) {
      await repository.save(annotation);
      _notifyAnnotationLocalChange();
    }
    if (mounted) setState(() {});
  }

  Future<void> _copyText(String text) async {
    final value = text.trim();
    if (value.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Texto copiado al portapapeles')),
      );
    }
  }

  Future<void> _addPageNote() async {
    if (_dialogOpen || _totalPages <= 0) return;
    _dialogOpen = true;
    try {
      final page = _page;
      final draft = await showAnnotationEditorDialog(
        context,
        title: 'Nueva nota (página $page)',
        showColors: false,
        requireNote: true,
      );
      if (draft == null || !mounted) return;
      final repository = _repository;
      if (repository == null) return;
      final now = DateTime.now().toUtc();
      final annotation = BookAnnotation(
        id: _newAnnotationId(),
        itemId: widget.comicId,
        userId: _userId,
        kind: AnnotationKind.note,
        format: 'pdf',
        page: page,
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
        SnackBar(content: Text('Nota añadida en la página $page')),
      );
    } catch (e) {
      logger.w('Could not add PDF page note: $e');
    } finally {
      _dialogOpen = false;
    }
  }

  void _jumpAnnotation(int direction) {
    if (_annotations.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay anotaciones en este libro')),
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
    unawaited(_goTo(annotation.page));
    final label =
        annotation.note.isNotEmpty ? annotation.note : annotation.selectedText;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Anotación ${nextIndex + 1}/${sorted.length} · página ${annotation.page}${label.isEmpty ? '' : ': $label'}',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _showAnnotationActionSheet(BookAnnotation annotation) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                leading: Icon(_annotationIcon(annotation)),
                title: Text(
                  'Página ${annotation.page} · ${_annotationKindLabel(annotation)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: annotation.note.isNotEmpty
                    ? Text(annotation.note)
                    : (annotation.selectedText.isNotEmpty
                        ? Text(
                            '«${annotation.selectedText.length > 140 ? '${annotation.selectedText.substring(0, 140)}…' : annotation.selectedText}»',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          )
                        : null),
              ),
              if (annotation.kind != AnnotationKind.bookmark) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Text('Color',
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
                            key: Key('pdfSheetColor-$color'),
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
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Editar'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(_editAnnotation(annotation));
                },
              ),
              if (annotation.selectedText.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.copy_outlined),
                  title: const Text('Copiar texto'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(_copyText(annotation.selectedText));
                  },
                ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Eliminar'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(_deleteAnnotation(annotation));
                },
              ),
              ListTile(
                leading: const Icon(Icons.close),
                title: const Text('Cerrar'),
                onTap: () => Navigator.of(sheetContext).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showShortcutsHelp() {
    showKeyboardShortcutsDialog(
      context,
      title: 'Atajos de teclado · PDF',
      entries: const [
        ShortcutHelpEntry(keys: '← / →', action: 'Página anterior / siguiente'),
        ShortcutHelpEntry(
            keys: 'RePág / AvPág / Espacio',
            action: 'Página siguiente / anterior'),
        ShortcutHelpEntry(
            keys: 'Inicio / Fin', action: 'Primera / última página'),
        ShortcutHelpEntry(keys: 'F11', action: 'Pantalla completa'),
        ShortcutHelpEntry(
            keys: '+ / - / 0', action: 'Acercar / alejar / ajustar página'),
        ShortcutHelpEntry(
            keys: 'Ctrl + rueda / Pinch', action: 'Zoom en el visor'),
        ShortcutHelpEntry(keys: 'Ctrl+F', action: 'Buscar en el documento'),
        ShortcutHelpEntry(keys: 'B', action: 'Marcador de página'),
        ShortcutHelpEntry(keys: 'N', action: 'Añadir nota a la página actual'),
        ShortcutHelpEntry(
            keys: '[ / ]', action: 'Anotación anterior / siguiente'),
        ShortcutHelpEntry(
            keys: 'Clic derecho sobre selección',
            action: 'Menú contextual: resaltar, color, nota, copiar'),
        ShortcutHelpEntry(keys: '? / F1', action: 'Mostrar esta ayuda'),
      ],
    );
  }

  Future<void> _toggleBookmark() async {
    if (_totalPages <= 0) return;
    final page = _page;
    final existing = _annotations
        .where((a) => a.page == page && a.kind == AnnotationKind.bookmark)
        .toList();
    final repository = _repository;
    if (existing.isNotEmpty) {
      if (repository != null) {
        for (final annotation in existing) {
          await repository.softDelete(annotation.id);
        }
        _notifyAnnotationLocalChange();
      }
      if (!mounted) return;
      setState(() {
        final ids = existing.map((a) => a.id).toSet();
        _annotations.removeWhere((a) => ids.contains(a.id));
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Marcador eliminado de la página $page')),
      );
      return;
    }
    if (repository == null) return;
    final now = DateTime.now().toUtc();
    final annotation = BookAnnotation(
      id: _newAnnotationId(),
      itemId: widget.comicId,
      userId: _userId,
      kind: AnnotationKind.bookmark,
      format: 'pdf',
      page: page,
      color: 0xFFFFC107,
      createdAt: now,
      updatedAt: now,
      dirty: true,
    );
    await repository.save(annotation);
    _notifyAnnotationLocalChange();
    if (!mounted) return;
    setState(() => _annotations.add(annotation));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Marcador añadido en la página $page')),
    );
  }

  Future<void> _createAnnotationFromSelection(
    PdfTextSelectionDelegate delegate, {
    int? colorOverride,
    bool withNote = true,
  }) async {
    if (_dialogOpen || !_viewerReady) return;
    _dialogOpen = true;
    try {
      final ranges = await delegate.getSelectedTextRanges();
      if (ranges.isEmpty) return;
      var selectedText = (await delegate.getSelectedText()).trim();
      if (selectedText.isEmpty) {
        selectedText = ranges.map((r) => r.text.trim()).join(' ').trim();
      }
      var selectedColor = colorOverride ?? kAnnotationColors.first;
      var note = '';
      if (withNote) {
        if (!mounted) return;
        final draft = await showAnnotationEditorDialog(
          context,
          title: 'Nueva anotación',
          initialColor: selectedColor,
          previewText: selectedText,
        );
        if (!mounted) return;
        if (draft == null) return;
        selectedColor = draft.color;
        note = draft.note;
      }

      final repository = _repository;
      final now = DateTime.now().toUtc();
      final created = <BookAnnotation>[];
      final grouped = <int, List<PdfPageTextRange>>{};
      for (final range in ranges) {
        grouped.putIfAbsent(range.pageNumber, () => []).add(range);
      }
      final pages = _controller.pages;
      for (final entry in grouped.entries) {
        final pageNumber = entry.key;
        if (pageNumber < 1 || pageNumber > pages.length) continue;
        final page = pages[pageNumber - 1];
        final rects = <double>[];
        final pieces = <String>[];
        for (final range in entry.value) {
          for (final fragment in range.enumerateFragmentBoundingRects()) {
            final bounds = fragment.bounds;
            rects.addAll(normalizePdfRect(
              left: bounds.left,
              top: bounds.top,
              right: bounds.right,
              bottom: bounds.bottom,
              pageWidth: page.width,
              pageHeight: page.height,
            ));
          }
          final piece = range.text.trim();
          if (piece.isNotEmpty) pieces.add(piece);
        }
        if (rects.isEmpty) continue;
        created.add(BookAnnotation(
          id: _newAnnotationId(),
          itemId: widget.comicId,
          userId: _userId,
          kind: note.isEmpty ? AnnotationKind.highlight : AnnotationKind.note,
          format: 'pdf',
          page: pageNumber,
          rects: rects,
          selectedText: pieces.isEmpty ? selectedText : pieces.join(' ').trim(),
          note: note,
          color: selectedColor,
          createdAt: now,
          updatedAt: now,
          dirty: true,
        ));
      }
      if (created.isNotEmpty && repository != null) {
        await repository.saveAll(created);
        _notifyAnnotationLocalChange();
        if (!mounted) return;
        setState(() => _annotations.addAll(created));
      }
      await delegate.clearTextSelection();
      if (mounted) setState(() => _hasSelection = false);
    } catch (e) {
      logger.w('Could not create PDF annotation: $e');
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> _editAnnotation(BookAnnotation annotation) async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    try {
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
      if (draft == null || !mounted) return;
      annotation
        ..color = draft.color
        ..note = draft.note;
      if (annotation.kind != AnnotationKind.bookmark) {
        if (annotation.rects.isNotEmpty) {
          annotation.kind = draft.note.isEmpty
              ? AnnotationKind.highlight
              : AnnotationKind.note;
        } else if (annotation.kind != AnnotationKind.note) {
          annotation.kind = draft.note.isEmpty
              ? AnnotationKind.highlight
              : AnnotationKind.note;
        }
      }
      final repository = _repository;
      if (repository == null) return;
      await repository.save(annotation);
      _notifyAnnotationLocalChange();
      if (!mounted) return;
      setState(() {});
    } catch (e) {
      logger.w('Could not edit PDF annotation: $e');
    } finally {
      _dialogOpen = false;
    }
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
                if (annotation.selectedText.isNotEmpty) ...[
                  Text(
                    '«${annotation.selectedText}»',
                    style: const TextStyle(fontStyle: FontStyle.italic),
                  ),
                  const SizedBox(height: 10),
                ],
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
            if (annotation.selectedText.isNotEmpty)
              TextButton.icon(
                onPressed: () {
                  unawaited(_copyText(annotation.selectedText));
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
        final repository = _repository;
        if (repository != null) {
          await repository.softDelete(annotation.id);
          _notifyAnnotationLocalChange();
        }
        if (!mounted) return;
        setState(() => _annotations.removeWhere((a) => a.id == annotation.id));
      }
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> _clearPdfSelection() async {
    if (!_viewerReady) return;
    try {
      await _controller.textSelectionDelegate.clearTextSelection();
    } catch (_) {}
    if (mounted) setState(() => _hasSelection = false);
  }

  Widget _buildSelectionBar(ThemeData theme) {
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
                    key: Key('pdfColor-$color'),
                    customBorder: const CircleBorder(),
                    onTap: _dialogOpen
                        ? null
                        : () => _createAnnotationFromSelection(
                              _controller.textSelectionDelegate,
                              colorOverride: color,
                              withNote: false,
                            ),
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
              key: const Key('pdfAddNoteButton'),
              onPressed: _dialogOpen
                  ? null
                  : () => _createAnnotationFromSelection(
                        _controller.textSelectionDelegate,
                        withNote: true,
                      ),
              icon: const Icon(Icons.edit_note, size: 18),
              label: const Text('Nota'),
            ),
            IconButton(
              key: const Key('pdfClearSelectionButton'),
              tooltip: 'Cancelar selección',
              icon: const Icon(Icons.close),
              onPressed: _clearPdfSelection,
            ),
          ],
        ),
      ),
    );
  }

  void _jumpFromPanel(BookAnnotation annotation) {
    _lastJumpedAnnotationId = annotation.id;
    unawaited(_goTo(annotation.page));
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

  void _toggleAnnotationsPanel() {
    if (isWideAnnotationsLayout(context)) {
      setState(() => _showAnnotationsPanel = !_showAnnotationsPanel);
    } else {
      unawaited(_showAnnotationsSheet());
    }
  }

  void _onViewerReady(PdfDocument document, PdfViewerController controller) {
    if (!mounted) return;
    final total = document.pages.length;
    final current =
        _page < 1 ? 1 : (_page > total ? math.max(1, total) : _page);
    setState(() {
      _viewerReady = true;
      _totalPages = total;
      _page = current;
    });
    _prefetchPdfRawAround(current);
  }

  List<Widget> _buildPageOverlays(
    BuildContext context,
    Rect pageRect,
    PdfPage page,
  ) {
    final overlays = <Widget>[];
    final localPageRect = Rect.fromLTWH(0, 0, pageRect.width, pageRect.height);
    if (_ttsHighlightPage == page.pageNumber && _ttsHighlightRects.isNotEmpty) {
      final highlightColor = Colors.amber.withOpacity(0.38);
      for (var offset = 0;
          offset + 3 < _ttsHighlightRects.length;
          offset += 4) {
        final rect = pdfNormalizedRectAt(
          _ttsHighlightRects,
          offset,
          pageRect: localPageRect,
        );
        if (rect.isEmpty) continue;
        overlays.add(Positioned.fromRect(
          rect: rect,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: highlightColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ));
      }
    }
    final bookmarks = _annotations.where((a) =>
        a.page == page.pageNumber &&
        a.kind == AnnotationKind.bookmark &&
        a.deletedAt == null);
    for (final bookmark in bookmarks) {
      overlays.add(Positioned(
        top: 8,
        right: 8,
        child: PdfOverlayInteractionRegion(
          onTap: (_) {
            unawaited(_showAnnotationDetails(bookmark));
            return true;
          },
          onSecondaryTap: (_) {
            unawaited(_showAnnotationActionSheet(bookmark));
            return true;
          },
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.bookmark, color: Colors.amber, size: 20),
            ),
          ),
        ),
      ));
    }
    for (final annotation in _annotations) {
      if (annotation.page != page.pageNumber || annotation.rects.length < 4) {
        continue;
      }
      final color = Color(annotation.color);
      for (var offset = 0; offset + 3 < annotation.rects.length; offset += 4) {
        final rect = pdfNormalizedRectAt(
          annotation.rects,
          offset,
          pageRect: localPageRect,
        );
        if (rect.isEmpty) continue;
        overlays.add(Positioned.fromRect(
          rect: rect,
          child: PdfOverlayInteractionRegion(
            onTap: (_) {
              unawaited(_showAnnotationDetails(annotation));
              return true;
            },
            onSecondaryTap: (_) {
              unawaited(_showAnnotationActionSheet(annotation));
              return true;
            },
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color.withOpacity(0.38),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ));
      }
    }
    return overlays;
  }

  void _onViewerPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    if (_pageTransitionActive || !_viewerReady || !_controller.isReady) return;
    final delta =
        event.scrollDelta.dy != 0 ? event.scrollDelta.dy : event.scrollDelta.dx;
    if (delta == 0) return;
    if (HardwareKeyboard.instance.isControlPressed) {
      GestureBinding.instance.pointerSignalResolver.register(event, (resolved) {
        final scroll = resolved as PointerScrollEvent;
        if (scroll.scrollDelta.dy == 0) return;
        final current = _controller.currentZoom;
        final factor = scroll.scrollDelta.dy < 0 ? 1.1 : 1 / 1.1;
        final target = (current * factor)
            .clamp(_controller.minScale, _controller.maxScale)
            .toDouble();
        if ((target - current).abs() < 0.001) return;
        _controller.setZoom(
          scroll.localPosition,
          target,
          duration: const Duration(milliseconds: 0),
        );
      });
      return;
    }
    // In paged layouts the mouse wheel turns pages; vertical mode keeps native
    // scrolling through the document.
    if (_isVertical || _dialogOpen || _hasSelection) return;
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

  Widget _buildErrorBanner(
    BuildContext context,
    Object error,
    StackTrace? stackTrace,
    PdfDocumentRef documentRef,
  ) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.redAccent, size: 56),
            const SizedBox(height: 12),
            const Text(
              'No se pudo abrir el PDF con pdfrx.',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            SelectableText(
              '$error',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () {
                if (!mounted) return;
                setState(() {
                  _viewerReady = false;
                  _totalPages = 0;
                  _reloadTick++;
                });
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
            if (theme.brightness == Brightness.dark) const SizedBox.shrink(),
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
    final theme = Theme.of(context);
    final bookmarks = _annotations
        .where((a) => a.page == _page && a.kind == AnnotationKind.bookmark)
        .toList();
    return Focus(
      autofocus: true,
      onKeyEvent: _handleKey,
      child: Scaffold(
        key: _scaffoldKey,
        appBar: AppBar(
          title: Text(
            widget.title,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color:
                    theme.brightness == Brightness.dark ? Colors.white : null),
          ),
          actions: [
            IconButton(
              tooltip: 'Buscar (Ctrl+F)',
              icon: Icon(_showSearch ? Icons.search_off : Icons.search),
              onPressed: _showSearch ? _closeSearch : _openSearch,
            ),
            IconButton(
              tooltip: bookmarks.isEmpty
                  ? 'Añadir marcador (B)'
                  : 'Quitar marcador (B)',
              icon: Icon(
                bookmarks.isEmpty ? Icons.bookmark_border : Icons.bookmark,
                color: bookmarks.isEmpty ? null : Colors.amber,
              ),
              onPressed:
                  _viewerReady && _totalPages > 0 ? _toggleBookmark : null,
            ),
            IconButton(
              tooltip: 'Añadir nota a esta página (N)',
              icon: const Icon(Icons.sticky_note_2_outlined),
              onPressed: _viewerReady && _totalPages > 0 ? _addPageNote : null,
            ),
            IconButton(
              tooltip: 'Anotaciones (${_annotations.length})',
              icon: const Icon(Icons.bookmarks_outlined),
              color: _showAnnotationsPanel && isWideAnnotationsLayout(context)
                  ? theme.colorScheme.primary
                  : null,
              onPressed: _toggleAnnotationsPanel,
            ),
            IconButton(
              key: const Key('pdfTtsButton'),
              tooltip: 'Leer en voz alta (TTS)',
              icon: const Icon(Icons.record_voice_over_outlined),
              onPressed: () => unawaited(_openTtsPanel()),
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
          bottom: ReaderProgressBar(
            value: _totalPages > 0 ? _page / _totalPages : 0,
            loading: _loading,
          ),
        ),
        body: _loading
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    loc?.loadingComic ?? 'Cargando tu libro...',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              )
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline,
                              color: Colors.redAccent, size: 56),
                          const SizedBox(height: 12),
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: Text(loc?.ok ?? 'OK'),
                          ),
                        ],
                      ),
                    ),
                  )
                : Column(
                    children: [
                      if (_showSearch) _buildSearchBar(theme),
                      if (_audioPath.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 4),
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
                                    child: ColoredBox(
                                      color: const Color(0xFF2A2A2E),
                                      child: PageTurnHost(
                                        controller: _pageTurnHostController,
                                        child: PdfViewer.file(
                                        _path,
                                        key: ValueKey(_reloadTick),
                                        controller: _controller,
                                        initialPageNumber: _initialPage,
                                        params: PdfViewerParams(
                                          backgroundColor:
                                              const Color(0xFF2A2A2E),
                                          layoutStrategy: _layoutStrategy,
                                          paging: _paging,
                                          panEnabled: true,
                                          scaleEnabled: true,
                                          enableKeyboardNavigation: false,
                                          textSelectionParams:
                                              _textSelectionParams,
                                          pagePaintCallbacks:
                                              _pagePaintCallbacks,
                                          matchTextColor:
                                              Colors.yellow.withOpacity(0.35),
                                          activeMatchTextColor:
                                              Colors.orange.withOpacity(0.5),
                                          pageOverlaysBuilder:
                                              _buildPageOverlays,
                                          customizeContextMenuItems:
                                              _customizeContextMenuItems,
                                          onViewerReady: _onViewerReady,
                                          onPageChanged: _onPageChanged,
                                          errorBannerBuilder: _buildErrorBanner,
                                        ),
                                      ),
                                      ),
                                    ),
                                  ),
                                  Positioned.fill(
                                    child: Listener(
                                      behavior: HitTestBehavior.translucent,
                                      onPointerSignal: _onViewerPointerSignal,
                                      child: const SizedBox.expand(),
                                    ),
                                  ),
                                  if (_viewerReady)
                                    Positioned(
                                      right: 12,
                                      bottom: _hasSelection ? 86 : 12,
                                      child: _buildZoomControls(theme),
                                    ),
                                  if (_hasSelection &&
                                      _viewerReady &&
                                      !_dialogOpen)
                                    Positioned(
                                      left: 12,
                                      right: 72,
                                      bottom: 16,
                                      child: Center(
                                        child: SingleChildScrollView(
                                          scrollDirection: Axis.horizontal,
                                          child: _buildSelectionBar(theme),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (_showAnnotationsPanel &&
                                isWideAnnotationsLayout(context)) ...[
                              const VerticalDivider(width: 1),
                              SizedBox(
                                width: 340,
                                child: _buildAnnotationsSidePanel(),
                              ),
                            ],
                          ],
                        ),
                      ),
                      _buildBottomBar(context),
                    ],
                  ),
      ),
    );
  }

  Widget _buildZoomControls(ThemeData theme) {
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(14),
      color: theme.colorScheme.surface.withOpacity(0.92),
      child: ValueListenableBuilder<Matrix4>(
        valueListenable: _controller,
        builder: (context, matrix, _) {
          final ready = _viewerReady && _controller.isReady;
          final zoom = ready ? _controller.currentZoom : 1.0;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Acercar (+)',
                icon: const Icon(Icons.add),
                onPressed: ready ? _zoomIn : null,
                visualDensity: VisualDensity.compact,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '${(zoom * 100).round()}%',
                  style: theme.textTheme.labelSmall,
                ),
              ),
              IconButton(
                tooltip: 'Alejar (-)',
                icon: const Icon(Icons.remove),
                onPressed: ready ? _zoomOut : null,
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: 'Ajustar página (0)',
                icon: const Icon(Icons.fit_screen),
                onPressed: ready ? _resetZoom : null,
                visualDensity: VisualDensity.compact,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.surface,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            IconButton(
              tooltip: 'Previous page (←)',
              icon: Icon(_isRtl ? Icons.chevron_right : Icons.chevron_left),
              onPressed: _page > 1 ? _previous : null,
            ),
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: _totalPages > 0 ? _showGoToPageDialog : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                child: Text(
                  '$_page / ${_totalPages > 0 ? _totalPages : '…'}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Slider(
                value: _totalPages > 1
                    ? _page.toDouble().clamp(1, _totalPages.toDouble())
                    : 1,
                min: 1,
                max: _totalPages > 1 ? _totalPages.toDouble() : 2,
                onChanged: _totalPages > 1
                    ? (value) => setState(() => _page = value.round())
                    : null,
                onChangeEnd:
                    _totalPages > 1 ? (value) => _goTo(value.round()) : null,
              ),
            ),
            IconButton(
              tooltip: 'Next page (→)',
              icon: Icon(_isRtl ? Icons.chevron_left : Icons.chevron_right),
              onPressed: _totalPages > 0 && _page < _totalPages ? _next : null,
            ),
          ],
        ),
      ),
    );
  }
}
