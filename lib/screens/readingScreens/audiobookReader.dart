// Audiobook player with resume, ±30 s skipping, playback speed and keyboard
// shortcuts (Space = play/pause, ←/→ = seek).

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/l10n.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/reader_settings.dart';
import 'package:jellybris/services/reader_settings_controller.dart';
import 'package:jellybris/services/reading_session_tracker.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/variables.dart';
import 'package:jellybris/widgets/reader_progress_bar.dart';
import 'package:jellybris/widgets/roundedImageWithShadow.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/legacy.dart';

class AudioBookReader extends StatefulWidget {
  final String title;
  final String audioBookId;

  const AudioBookReader({
    super.key,
    required this.title,
    required this.audioBookId,
  });

  @override
  State<AudioBookReader> createState() => _AudioBookReaderState();
}

class _AudioBookReaderState extends State<AudioBookReader> {
  final AudioPlayer _player = AudioPlayer();
  final List<StreamSubscription> _subscriptions = [];
  Timer? _saveTimer;
  String _audioPath = '';
  String _imageUrl = 'asset';
  String? _error;
  bool _loading = true;
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  double _playbackSpeed = 1.0;

  @override
  void initState() {
    super.initState();
    _listen();
    unawaited(ReadingSessionTracker.instance
        .startSession(itemId: widget.audioBookId));
    _load();
    _saveTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _savePosition(),
    );
  }

  void _listen() {
    _subscriptions.add(_player.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() => _isPlaying = state == PlayerState.playing);
    }));
    _subscriptions.add(_player.onDurationChanged.listen((duration) {
      if (!mounted) return;
      setState(() => _duration = duration);
    }));
    _subscriptions.add(_player.onPositionChanged.listen((position) {
      if (!mounted) return;
      setState(() => _position = position);
    }));
    _subscriptions.add(_player.onPlayerComplete.listen((_) async {
      if (!mounted) return;
      setState(() {
        _isPlaying = false;
        _position = _duration;
      });
      await _savePosition(finished: true);
    }));
  }

  Future<void> _load() async {
    try {
      final isar = Isar.getInstance();
      final entry = await isar?.entrys
          .where()
          .filter()
          .idEqualTo(widget.audioBookId)
          .findFirst();
      if (entry == null) throw 'This audiobook is not in the local database.';
      final path = entry.filePath;
      if (path.isEmpty) throw 'The audio file path is missing.';
      await _player.setSource(DeviceFileSource(path));
      try {
        final prefs = await SharedPreferences.getInstance();
        final settings = await ReaderSettingsController.instance
            .resolveSettingsForBook(prefs, widget.audioBookId);
        _playbackSpeed = settings.audioPlaybackSpeed;
        await _player.setPlaybackRate(_playbackSpeed);
      } catch (_) {
        // Keep the default playback speed if settings cannot be read.
      }
      final duration = await _player.getDuration() ?? Duration.zero;
      Duration saved = Duration(milliseconds: entry.pageNum);
      if (saved > duration && duration > Duration.zero) saved = duration;
      if (saved > Duration.zero) await _player.seek(saved);
      if (!mounted) return;
      setState(() {
        _audioPath = path;
        _imageUrl = entry.imagePath;
        _duration = duration;
        _position = saved;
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

  Future<void> _savePosition({bool finished = false}) async {
    if (_audioPath.isEmpty) return;
    final isar = Isar.getInstance();
    if (isar == null) return;
    final entry = await isar.entrys
        .where()
        .filter()
        .idEqualTo(widget.audioBookId)
        .findFirst();
    if (entry == null) return;
    entry.pageNum = _position.inMilliseconds;
    if (_duration.inMilliseconds > 0) {
      entry.progress =
          (_position.inMilliseconds / _duration.inMilliseconds) * 100;
    }
    if (finished) entry.progress = 100;
    await isar.writeTxn(() async {
      await isar.entrys.put(entry);
    });
    unawaited(ReadingSyncController.instance.onProgressChanged(
      itemId: widget.audioBookId,
      percentage: entry.progress,
      position: '${entry.pageNum}',
      isFinished: entry.progress >= 100,
    ));
  }

  Future<void> _togglePlay() async {
    if (_audioPath.isEmpty) return;
    if (_isPlaying) {
      await _player.pause();
      await _savePosition();
    } else {
      if (_duration > Duration.zero && _position >= _duration) {
        await _player.seek(Duration.zero);
      }
      await _player.resume();
      if (mounted) setState(() => _isPlaying = true);
    }
  }

  Future<void> _seekBy(int seconds) async {
    if (_audioPath.isEmpty) return;
    var target = _position + Duration(seconds: seconds);
    if (target < Duration.zero) target = Duration.zero;
    if (_duration > Duration.zero && target > _duration) target = _duration;
    await _player.seek(target);
    if (mounted) setState(() => _position = target);
  }

  Future<void> _seekTo(double milliseconds) async {
    final target = Duration(milliseconds: milliseconds.round());
    await _player.seek(target);
    if (mounted) setState(() => _position = target);
  }

  Future<void> _setSpeed(double speed) async {
    setState(() => _playbackSpeed = speed);
    await _player.setPlaybackRate(speed);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(audioPlaybackSpeedPreference, speed);
      await ReaderSettingsController.instance.markLocalSettingsChanged(prefs);
    } catch (_) {
      // The player speed still applies for this session.
    }
  }

  Future<void> _toggleFullscreen() async {
    if (!isDesktopPlatform) return;
    final isFull = await windowManager.isFullScreen();
    await windowManager.setFullScreen(!isFull);
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.space) {
      _togglePlay();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      _seekBy(15);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      _seekBy(-15);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    unawaited(ReadingSessionTracker.instance.endSession());
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _savePosition();
    _player.stop();
    _player.dispose();
    super.dispose();
  }

  String _format(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    final m = two(d.inMinutes.remainder(60));
    final s = two(d.inSeconds.remainder(60));
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, overflow: TextOverflow.ellipsis),
        actions: [
          if (isDesktopPlatform)
            IconButton(
              tooltip: 'Full screen (F11)',
              icon: const Icon(Icons.fullscreen),
              onPressed: _toggleFullscreen,
            ),
          const SizedBox(width: 6),
        ],
        bottom: ReaderProgressBar(
          value: _duration > Duration.zero
              ? _position.inMilliseconds / _duration.inMilliseconds
              : 0,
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
              : Focus(
                  autofocus: true,
                  onKeyEvent: _handleKey,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 300),
                              child: RoundedImageWithShadow(
                                imageUrl: _imageUrl,
                                radius: 18,
                              ),
                            ),
                            const SizedBox(height: 22),
                            Text(
                              widget.title,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Audiobook',
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant),
                            ),
                            const SizedBox(height: 20),
                            Slider(
                              value: _duration.inMilliseconds > 0
                                  ? _position.inMilliseconds
                                      .clamp(0, _duration.inMilliseconds)
                                      .toDouble()
                                  : 0,
                              max: _duration.inMilliseconds > 0
                                  ? _duration.inMilliseconds.toDouble()
                                  : 1,
                              onChanged: _duration.inMilliseconds > 0
                                  ? (value) => setState(() => _position =
                                      Duration(milliseconds: value.round()))
                                  : null,
                              onChangeEnd: _seekTo,
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(_format(_position)),
                                  Text(_format(_duration)),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                IconButton(
                                  tooltip: 'Back 30 seconds',
                                  iconSize: 30,
                                  icon: const Icon(Icons.replay_10_rounded),
                                  onPressed: () => _seekBy(-30),
                                ),
                                const SizedBox(width: 10),
                                FilledButton(
                                  onPressed: _togglePlay,
                                  style: FilledButton.styleFrom(
                                    shape: const CircleBorder(),
                                    padding: const EdgeInsets.all(18),
                                  ),
                                  child: Icon(
                                    _isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 36,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                IconButton(
                                  tooltip: 'Forward 30 seconds',
                                  iconSize: 30,
                                  icon: const Icon(Icons.forward_30_rounded),
                                  onPressed: () => _seekBy(30),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            PopupMenuButton<double>(
                              tooltip: 'Playback speed',
                              initialValue: _playbackSpeed,
                              onSelected: _setSpeed,
                              itemBuilder: (context) => [
                                for (final speed in const [
                                  0.75,
                                  1.0,
                                  1.25,
                                  1.5,
                                  1.75,
                                  2.0,
                                  2.5,
                                  3.0
                                ])
                                  PopupMenuItem(
                                    value: speed,
                                    child: Text('${speed}x'),
                                  ),
                              ],
                              child: Chip(
                                avatar: const Icon(Icons.speed, size: 18),
                                label: Text(context.l10n.speedValue('$_playbackSpeed')),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Space: play/pause  ·  ←/→: seek 15 s',
                              style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
    );
  }
}
