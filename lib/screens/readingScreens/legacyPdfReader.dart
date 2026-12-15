// Legacy PDF reader powered by pdfx (PDFium). Kept as fallback while the
// pdfrx-based reader reaches full parity (E2-T3).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/providers/updatePagenum.dart';
import 'package:jellybris/screens/AudioPicker.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/variables.dart';
import 'package:jellybris/widgets/AudioPlayerWidget.dart';
import 'package:pdfx/pdfx.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/legacy.dart';

class LegacyPdfReader extends StatefulWidget {
  final String comicId;
  final String title;

  const LegacyPdfReader({super.key, required this.comicId, required this.title});

  @override
  State<LegacyPdfReader> createState() => _LegacyPdfReaderState();
}

class _LegacyPdfReaderState extends State<LegacyPdfReader> {
  PdfController? _controller;
  bool _loading = true;
  String? _error;
  int _page = 1;
  int _totalPages = 0;
  String _direction = 'ltr';
  String _audioPath = '';

  bool get _isVertical => _direction == 'vertical';
  bool get _isRtl => _direction == 'rtl';

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _direction = (prefs.getString('readingDirection') ?? 'ltr').toLowerCase();
      final isar = Isar.getInstance();
      final entry = await isar?.entrys.where().idEqualTo(widget.comicId).findFirst();
      if (entry == null) throw 'This book is not in the local database.';
      final path = entry.filePath;
      if (path.isEmpty) throw 'The PDF file path is missing.';
      _page = entry.pageNum < 1 ? 1 : entry.pageNum;
      final controller = PdfController(
        document: PdfDocument.openFile(path),
        initialPage: _page,
      );
      if (!mounted) {
        controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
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
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _savePage(int page) async {
    final isar = Isar.getInstance();
    if (isar == null) return;
    final entry = await isar.entrys.where().idEqualTo(widget.comicId).findFirst();
    if (entry == null) return;
    entry.pageNum = page;
    if (_totalPages > 0) {
      entry.progress = (page / _totalPages) * 100;
    }
    await isar.writeTxn(() async {
      await isar.entrys.put(entry);
    });
    unawaited(updatePagenum(entry.id, entry.pageNum));
  }

  Future<void> _goTo(int page) async {
    final controller = _controller;
    if (controller == null) return;
    final target = page.clamp(1, _totalPages > 0 ? _totalPages : page);
    if (target == _page) return;
    controller.jumpToPage(target);
  }

  void _next() {
    if (_totalPages == 0 || _page >= _totalPages) return;
    _controller?.nextPage(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  void _previous() {
    if (_page <= 1) return;
    _controller?.previousPage(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  Future<void> _toggleFullscreen() async {
    if (!isDesktopPlatform) return;
    final isFull = await windowManager.isFullScreen();
    await windowManager.setFullScreen(!isFull);
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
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
    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.pageUp) {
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
    if (key == LogicalKeyboardKey.f11) {
      _toggleFullscreen();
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

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.title,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white
                  : null),
        ),
        actions: [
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
      body: _loading
          ? const Center(child: CircularProgressIndicator())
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
              : Focus(
                  autofocus: true,
                  onKeyEvent: _handleKey,
                  child: Column(
                    children: [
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
                      Expanded(
                        child: ColoredBox(
                          color: const Color(0xFF2A2A2E),
                          child: PdfView(
                            controller: _controller!,
                            scrollDirection:
                                _isVertical ? Axis.vertical : Axis.horizontal,
                            reverse: _isRtl && !_isVertical,
                            pageSnapping: !_isVertical,
                            onDocumentLoaded: (document) {
                              if (mounted) {
                                setState(() => _totalPages = document.pagesCount);
                              }
                            },
                            onPageChanged: (page) {
                              setState(() => _page = page);
                              _savePage(page);
                            },
                            onDocumentError: (error) {
                              logger.e('PDF error: $error');
                              if (mounted) setState(() => _error = '$error');
                            },
                          ),
                        ),
                      ),
                      Container(
                        color: Theme.of(context).colorScheme.surface,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        child: SafeArea(
                          top: false,
                          child: Row(
                            children: [
                              IconButton(
                                tooltip: 'Previous page (←)',
                                icon: Icon(_isRtl
                                    ? Icons.chevron_right
                                    : Icons.chevron_left),
                                onPressed: _page > 1 ? _previous : null,
                              ),
                              Text(
                                '$_page / ${_totalPages > 0 ? _totalPages : '…'}',
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Slider(
                                  value: _totalPages > 1
                                      ? _page.toDouble().clamp(1, _totalPages.toDouble())
                                      : 1,
                                  min: 1,
                                  max: _totalPages > 1
                                      ? _totalPages.toDouble()
                                      : 2,
                                  onChanged: _totalPages > 1
                                      ? (value) => _goTo(value.round())
                                      : null,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Next page (→)',
                                icon: Icon(_isRtl
                                    ? Icons.chevron_left
                                    : Icons.chevron_right),
                                onPressed: _totalPages > 0 && _page < _totalPages
                                    ? _next
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
