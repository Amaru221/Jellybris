// EPUB reader powered by Epub.js inside a WebView (WebView2 on Windows,
// native WebView on Android/iOS/macOS).
//
// Platforms without a supported WebView (Linux, decision D-10) and any WebView
// failure fall back to LegacyEpubReader (jellybook_epub_view).

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/screens/AudioPicker.dart';
import 'package:jellybris/screens/readingScreens/legacyEpubReader.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/utils/epub_text_fix.dart';
import 'package:jellybris/variables.dart';
import 'package:jellybris/widgets/AudioPlayerWidget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:window_manager/legacy.dart';

class EpubReader extends StatefulWidget {
  final String title;
  final String comicId;

  const EpubReader({super.key, required this.title, required this.comicId});

  @override
  State<EpubReader> createState() => _EpubReaderState();
}

class _EpubReaderState extends State<EpubReader> {
  static const List<int> _annotationColors = [
    0xFFFFEB3B, // yellow
    0xFFA5D6A7, // green
    0xFF90CAF9, // blue
    0xFFF48FB1, // pink
  ];

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  InAppWebViewController? _webViewController;
  bool _useFallback = false;
  bool _loading = true;
  String? _error;
  String _epubBase64 = '';
  String _initialCfi = '';
  String _userId = '';
  Entry? _entry;
  List<BookAnnotation> _annotations = [];
  List<Map<String, dynamic>> _toc = [];
  String _chapterTitle = '';
  double _progress = 0;
  String _audioPath = '';
  Timer? _saveTimer;
  String _pendingCfi = '';
  double _pendingProgress = 0;

  @override
  void initState() {
    super.initState();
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
    _saveTimer?.cancel();
    if (_pendingCfi.isNotEmpty) {
      unawaited(_saveProgress());
    }
    super.dispose();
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
      final userId = prefs.getString('UserId') ?? '';
      final annotations = await isar.bookAnnotations
          .filter()
          .itemIdEqualTo(widget.comicId)
          .and()
          .userIdEqualTo(userId)
          .and()
          .deletedAtIsNull()
          .sortByCreatedAt()
          .findAll();
      final bytes = await File(path).readAsBytes();
      final base64 = base64Encode(bytes);

      if (!mounted) return;
      setState(() {
        _entry = entry;
        _userId = userId;
        _annotations = annotations;
        _epubBase64 = base64;
        _initialCfi = entry.epubCfi;
        _chapterTitle = widget.title;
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
    if (mounted) {
      setState(() {
        _progress = pct.clamp(0.0, 1.0);
        if (chapter.isNotEmpty) _chapterTitle = chapter;
      });
    }
    _scheduleSave();
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 1), _saveProgress);
  }

  Future<void> _saveProgress() async {
    final entry = _entry;
    if (entry == null || _pendingCfi.isEmpty) return;
    final isar = Isar.getInstance();
    if (isar == null) return;
    entry.epubCfi = _pendingCfi;
    if (_pendingProgress > 0) {
      entry.progress = math.max(entry.progress, _pendingProgress * 100);
    } else if (entry.progress < 1) {
      entry.progress = 1;
    }
    await isar.writeTxn(() async {
      await isar.entrys.put(entry);
    });
  }

  Future<void> _handleSelected(dynamic args) async {
    final data = _firstArg(args);
    final cfi = (data['cfiRange'] ?? '').toString();
    final selectedText =
        stripWordJoiners((data['selectedText'] ?? '').toString()).trim();
    if (cfi.isEmpty) return;

    var selectedColor = _annotationColors.first;
    final noteController = TextEditingController();
    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Nueva anotación'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (selectedText.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest
                          .withOpacity(0.5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '«$selectedText»',
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontStyle: FontStyle.italic),
                    ),
                  ),
                const SizedBox(height: 14),
                const Text('Color', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final color in _annotationColors)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => setDialogState(() => selectedColor = color),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: Color(color),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selectedColor == color
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.transparent,
                                width: 3,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: noteController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Nota (opcional)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    final note = noteController.text.trim();
    noteController.dispose();
    if (!mounted) return;

    if (shouldSave != true) {
      await _callJs('window.JellybrisReader.clearSelection();');
      return;
    }

    final now = DateTime.now().toUtc();
    final annotation = BookAnnotation(
      id: _newAnnotationId(),
      itemId: widget.comicId,
      userId: _userId,
      kind: note.isEmpty ? AnnotationKind.highlight : AnnotationKind.note,
      format: 'epub',
      cfiStart: cfi,
      selectedText: selectedText,
      note: note,
      color: selectedColor,
      createdAt: now,
      updatedAt: now,
      dirty: true,
    );
    final isar = Isar.getInstance();
    await isar?.writeTxn(() async {
      await isar.bookAnnotations.put(annotation);
    });
    if (!mounted) return;
    setState(() => _annotations.add(annotation));
    await _applyAnnotationToJs(annotation);
  }

  Future<void> _handleAnnotationClicked(dynamic args) async {
    final data = _firstArg(args);
    final id = (data['id'] ?? '').toString();
    if (id.isEmpty) return;
    final index = _annotations.indexWhere((a) => a.id == id && !a.isDeleted);
    if (index < 0) return;
    final annotation = _annotations[index];

    final delete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(annotation.kind == AnnotationKind.note
            ? 'Nota'
            : 'Subrayado'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                const Text('Sin nota.',
                    style: TextStyle(color: Colors.grey)),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Eliminar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );

    if (delete == true && mounted) {
      final now = DateTime.now().toUtc();
      annotation
        ..deletedAt = now
        ..updatedAt = now
        ..dirty = true;
      final isar = Isar.getInstance();
      await isar?.writeTxn(() async {
        await isar.bookAnnotations.put(annotation);
      });
      if (!mounted) return;
      setState(() => _annotations.removeWhere((a) => a.id == id));
      await _callJs(
          'window.JellybrisReader.removeAnnotation(${jsonEncode(id)});');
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
      setState(() => _error = message);
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers Dart -> JS
  // ---------------------------------------------------------------------------

  String _newAnnotationId() {
    final random = math.Random.secure().nextInt(0x7fffffff);
    return 'ann-${DateTime.now().microsecondsSinceEpoch.toRadixString(16)}-'
        '${random.toRadixString(16)}';
  }

  Future<void> _applyAnnotationToJs(BookAnnotation annotation) async {
    final map = {
      'id': annotation.id,
      'cfiStart': annotation.cfiStart,
      'cfiEnd': annotation.cfiEnd,
      'color': annotation.color,
      'note': annotation.note,
      'kind': annotation.kind.name,
    };
    await _callJs(
        'window.JellybrisReader.addAnnotation(${jsonEncode(map)});');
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

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.f11) {
      _toggleFullscreen();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.pageDown ||
        key == LogicalKeyboardKey.space) {
      _callJs('window.JellybrisReader.next();');
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.pageUp) {
      _callJs('window.JellybrisReader.prev();');
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.home) {
      _callJs('window.JellybrisReader.goTo();');
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _onAudioPickerPressed() async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (context) => AudioPicker()),
    );
    if (result != null && mounted) setState(() => _audioPath = result);
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (_useFallback) {
      return LegacyEpubReader(title: widget.title, comicId: widget.comicId);
    }

    final loc = AppLocalizations.of(context);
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
          title: Text(
            _chapterTitle.isNotEmpty ? _chapterTitle : widget.title,
            overflow: TextOverflow.ellipsis,
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: LinearProgressIndicator(
              value: _progress,
              minHeight: 3,
              backgroundColor: Colors.transparent,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Índice',
              icon: const Icon(Icons.toc_rounded),
              onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
            ),
            if (isDesktopPlatform)
              IconButton(
                tooltip: 'Pantalla completa (F11)',
                icon: const Icon(Icons.fullscreen),
                onPressed: _toggleFullscreen,
              ),
            IconButton(
              tooltip: 'Audio de acompañamiento',
              icon: Icon(_audioPath.isEmpty ? Icons.audiotrack : Icons.queue_music),
              onPressed: _onAudioPickerPressed,
            ),
            const SizedBox(width: 6),
          ],
        ),
        endDrawer: _buildTocDrawer(context),
        body: _buildBody(context, loc),
      ),
    );
  }

  Widget _buildBody(BuildContext context, AppLocalizations? loc) {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(loc?.loadingComic ?? 'Abriendo tu libro...'),
          ],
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
              const Icon(Icons.error_outline, color: Colors.redAccent, size: 56),
              const SizedBox(height: 12),
              const Text(
                'No se pudo abrir el EPUB con el lector WebView.',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              SelectableText(
                _error!,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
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
                      });
                      _load();
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar'),
                  ),
                  FilledButton.icon(
                    onPressed: _switchToFallback,
                    icon: const Icon(Icons.menu_book_rounded),
                    label: const Text('Abrir lector clásico'),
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
        Expanded(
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
              disableVerticalScroll: true,
              disableHorizontalScroll: true,
            ),
            onWebViewCreated: (controller) {
              _webViewController = controller;
              controller.addJavaScriptHandler(
                handlerName: 'getBook',
                callback: (args) async => _bookPayload(),
              );
              controller.addJavaScriptHandler(
                handlerName: 'onReady',
                callback: (args) => null,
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
                _handleError([{'message': error.description}]);
              }
            },
          ),
        ),
      ],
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
            const Divider(height: 1),
            Expanded(
              child: _toc.isEmpty
                  ? const Center(child: Text('Cargando índice…'))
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
