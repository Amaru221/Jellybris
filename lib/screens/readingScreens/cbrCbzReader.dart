// Comic reader for extracted CBZ/CBR (image folders).
// Desktop-friendly: keyboard navigation, mouse dragging, zoom, page slider
// and optional background audio.

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:isar/isar.dart';
import 'package:jellybook/l10n/app_localizations.dart';
import 'package:jellybook/models/entry.dart';
import 'package:jellybook/providers/updatePagenum.dart';
import 'package:jellybook/screens/AudioPicker.dart';
import 'package:jellybook/utils/app_paths.dart';
import 'package:jellybook/variables.dart';
import 'package:jellybook/widgets/AudioPlayerWidget.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/legacy.dart';

class CbrCbzReader extends StatefulWidget {
  final String title;
  final String comicId;

  const CbrCbzReader({
    super.key,
    required this.title,
    required this.comicId,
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

  bool get _isVertical => _direction == 'vertical';
  bool get _isRtl => _direction == 'rtl';

  @override
  void initState() {
    super.initState();
    title = widget.title;
    comicId = widget.comicId;
    _load();
    _loadDirection();
  }

  @override
  void dispose() {
    _pageController?.dispose();
    _transformController.dispose();
    super.dispose();
  }

  Future<void> _loadDirection() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _direction = (prefs.getString('readingDirection') ?? 'ltr').toLowerCase();
    });
  }

  Future<void> _load() async {
    try {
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
          .where((f) => _imageExtensions.contains(p.extension(f.path).toLowerCase()))
          .toList();
      pages.sort((a, b) => compareNatural(
          p.relative(a.path, from: entry.folderPath).replaceAll('\\', '/'),
          p.relative(b.path, from: entry.folderPath).replaceAll('\\', '/')));

      if (pages.isEmpty) {
        throw 'No images were found inside this comic.';
      }
      final initial = entry.pageNum.clamp(0, pages.length - 1);
      if (!mounted) return;
      setState(() {
        _pages = pages.map((f) => f.path).toList();
        _currentIndex = initial;
        _pageController = PageController(initialPage: initial);
        _loading = false;
      });
      _precacheAround(initial);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  void _precacheAround(int index) {
    if (!mounted) return;
    for (final offset in [-1, 1]) {
      final i = index + offset;
      if (i >= 0 && i < _pages.length) {
        precacheImage(FileImage(File(_pages[i])), context).catchError((_) {});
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
  }

  void _onPageChanged(int index) {
    setState(() {
      _currentIndex = index;
      _scale = 1;
      _transformController.value = Matrix4.identity();
    });
    _saveProgress(index);
    _precacheAround(index);
  }

  Future<void> _goTo(int index, {bool animate = true}) async {
    if (_isVertical || _pageController == null || _pages.isEmpty) return;
    final target = index.clamp(0, _pages.length - 1);
    if (target == _currentIndex) return;
    if (animate && (target - _currentIndex).abs() <= 3) {
      await _pageController!.animateToPage(
        target,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    } else {
      _pageController!.jumpToPage(target);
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

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft) {
      _isRtl ? _next() : _previous();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.keyD) {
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
    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.pageUp) {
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
    if (key == LogicalKeyboardKey.digit0 ||
        key == LogicalKeyboardKey.numpad0) {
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
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (context) => AudioPicker()),
    );
    if (result != null && mounted) {
      setState(() => _audioPath = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(title, overflow: TextOverflow.ellipsis),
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
      body: _buildBody(loc),
    );
  }

  Widget _buildBody(AppLocalizations? loc) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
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
          Expanded(child: _isVertical ? _buildVertical() : _buildPaged()),
          if (!_isVertical) _buildControls(loc),
        ],
      ),
    );
  }

  Widget _buildPaged() {
    return Stack(
      children: [
        PageView.builder(
          controller: _pageController,
          reverse: _isRtl,
          itemCount: _pages.length,
          onPageChanged: _onPageChanged,
          itemBuilder: (context, index) {
            return InteractiveViewer(
              transformationController:
                  index == _currentIndex ? _transformController : null,
              minScale: 1,
              maxScale: 4,
              panEnabled: _scale > 1.01,
              boundaryMargin: const EdgeInsets.all(120),
              onInteractionUpdate: index == _currentIndex
                  ? (_) {
                      final scale =
                          _transformController.value.getMaxScaleOnAxis();
                      if ((scale - _scale).abs() > 0.02) {
                        setState(() => _scale = scale);
                      }
                    }
                  : null,
              child: SizedBox.expand(
                child: Image.file(
                  File(_pages[index]),
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (context, error, stackTrace) => const Center(
                    child: Icon(Icons.broken_image_outlined,
                        color: Colors.white38, size: 64),
                  ),
                ),
              ),
            );
          },
        ),
        // Click zones for turning pages (automatically hidden when zoomed).
        if (_scale <= 1.01) ...[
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
    );
  }

  Widget _buildVertical() {
    return InteractiveViewer(
      transformationController: _transformController,
      minScale: 1,
      maxScale: 4,
      boundaryMargin: const EdgeInsets.all(80),
      child: SingleChildScrollView(
        child: Column(
          children: [
            for (final page in _pages)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Image.file(
                  File(page),
                  fit: BoxFit.fitWidth,
                  width: double.infinity,
                  filterQuality: FilterQuality.medium,
                ),
              ),
          ],
        ),
      ),
    );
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
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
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
