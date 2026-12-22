// Audiobook player with resume, ±30 s skipping, playback speed, volume
// control and keyboard shortcuts (Space = play/pause, ←/→ = seek).

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/l10n.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/reader_settings.dart';
import 'package:jellybris/services/audiobook_player.dart';
import 'package:jellybris/services/audiobook_streaming_service.dart';
import 'package:jellybris/services/reader_settings_controller.dart';
import 'package:jellybris/services/reading_session_tracker.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/services/shared_download_cache.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/widgets/reader_progress_bar.dart';
import 'package:jellybris/variables.dart';
import 'package:jellybris/widgets/roundedImageWithShadow.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/legacy.dart';

class AudioBookReader extends StatefulWidget {
  final String title;
  final String audioBookId;

  /// When true, playback uses the Jellyfin streaming cache even if the
  /// audiobook is already downloaded locally.
  final bool preferStreaming;

  const AudioBookReader({
    super.key,
    required this.title,
    required this.audioBookId,
    this.preferStreaming = false,
  });

  @override
  State<AudioBookReader> createState() => _AudioBookReaderState();
}

class _AudioBookReaderState extends State<AudioBookReader> {
  final AppAudioPlayer _player = AppAudioPlayer();
  final List<StreamSubscription> _subscriptions = [];
  Timer? _saveTimer;
  Timer? _tickTimer;
  String _audioPath = '';
  String _imageUrl = 'asset';
  String? _error;
  bool _loading = true;
  bool _isPlaying = false;
  bool _saveInFlight = false;
  bool _saveAgain = false;
  bool _pendingFinishedSave = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  int _lastSavedMs = -1;
  double _playbackSpeed = 1.0;
  double _volume = 1.0;
  double _volumeBeforeMute = 1.0;
  bool _usingStreaming = false;
  int _streamTotalBytes = 0;
  AudiobookStreamSession? _streamSession;

  @override
  void initState() {
    super.initState();
    _listen();
    unawaited(ReadingSessionTracker.instance
        .startSession(itemId: widget.audioBookId));
    _load();
    _saveTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) {
        if (_isPlaying) unawaited(_savePosition());
      },
    );
    // Some platforms emit onPositionChanged sparsely (or only on seek), so
    // poll while playing to keep the slider and percentage moving smoothly.
    _tickTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _syncFromPlayer(),
    );
  }

  void _listen() {
    _subscriptions.add(_player.onPlayingChanged.listen((playing) {
      if (!mounted) return;
      if (_isPlaying && !playing) unawaited(_savePosition());
      setState(() => _isPlaying = playing);
    }));
    _subscriptions.add(_player.onDurationChanged.listen((duration) {
      if (!mounted || duration <= Duration.zero) return;
      setState(() => _duration = duration);
    }));
    _subscriptions.add(_player.onPositionChanged.listen((position) {
      if (!mounted) return;
      final max = _duration.inMilliseconds;
      final clamped =
          max > 0 && position.inMilliseconds > max ? _duration : position;
      setState(() => _position = clamped);
    }));
    _subscriptions.add(_player.onComplete.listen((_) async {
      if (!mounted) return;
      try {
        await _player.pause();
      } catch (_) {
        // The source may already be finished.
      }
      if (!mounted) return;
      setState(() {
        _isPlaying = false;
        if (_duration > Duration.zero) _position = _duration;
      });
      await _savePosition(finished: true);
    }));
  }

  Future<void> _syncFromPlayer() async {
    if (!mounted || _audioPath.isEmpty) return;
    try {
      final position = await _player.getCurrentPosition();
      Duration? duration;
      if (_duration == Duration.zero) {
        duration = await _player.getDuration();
      }
      if (!mounted) return;
      if (duration != null && duration > Duration.zero) {
        setState(() => _duration = duration!);
      }
      if (_isPlaying || position > _position) {
        final max = _duration.inMilliseconds;
        final clamped =
            max > 0 && position.inMilliseconds > max ? _duration : position;
        if (clamped != _position) {
          setState(() => _position = clamped);
        }
      }
    } catch (_) {
      // Position polling is best-effort; the stream listeners still work.
    }
  }

  Future<void> _releaseStreamSession() async {
    final session = _streamSession;
    _streamSession = null;
    if (session != null) {
      try {
        await session.dispose();
      } catch (e) {
        logger.w('Could not close audiobook stream session: $e');
      }
    }
  }

  Future<void> _setStreamingSource(Entry entry) async {
    final session = await AudiobookStreamingService.instance.openSession(entry);
    _streamSession = session;
    _audioPath = session.localUri.toString();
    _usingStreaming = true;
    _streamTotalBytes = session.totalBytes;
    await _player.setUrl(
      session.localUri.toString(),
      mimeType: session.contentType,
    );
  }

  Future<void> _retry() async {
    if (_loading) return;
    await _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      await _releaseStreamSession();
      try {
        await _player.stop();
      } catch (_) {
        // The player may not have a source yet.
      }
      final isar = Isar.getInstance();
      final entry = await isar?.entrys
          .where()
          .filter()
          .idEqualTo(widget.audioBookId)
          .findFirst();
      if (entry == null) throw 'This audiobook is not in the local database.';
      var streaming = widget.preferStreaming || !entry.downloaded;
      var path = entry.filePath;
      if (!streaming) {
        if (path.isEmpty || !await File(path).exists()) {
          // Repair old entries whose path was lost while the file still lives
          // in the shared download cache (fixes "The audio file path is
          // missing" when resuming a downloaded audiobook).
          final resolved =
              await SharedDownloadCache.instance.resolveEntryDownload(entry);
          if (resolved != null) {
            entry.folderPath = resolved.folderPath;
            entry.filePath = resolved.filePath;
            path = resolved.filePath;
            await isar?.writeTxn(() async {
              await isar.entrys.put(entry);
            });
            try {
              await SharedDownloadCache.instance
                  .addReference(resolved.folderPath);
            } catch (_) {}
          }
        }
        if (path.isEmpty || !await File(path).exists()) {
          // A missing local copy should not block playback when Jellyfin can
          // stream the audiobook instead.
          streaming = true;
        }
      }
      if (streaming) {
        await _setStreamingSource(entry);
      } else {
        await _player.setFilePath(path);
        _audioPath = path;
        _usingStreaming = false;
        _streamTotalBytes = 0;
      }
      try {
        final prefs = await SharedPreferences.getInstance();
        final settings = await ReaderSettingsController.instance
            .resolveSettingsForBook(prefs, widget.audioBookId);
        _playbackSpeed = settings.audioPlaybackSpeed;
        final storedVolume = prefs.getDouble(audioVolumePreference);
        if (storedVolume != null && storedVolume.isFinite) {
          _volume = storedVolume.clamp(0.0, 1.0).toDouble();
        }
        if (_volume > 0) _volumeBeforeMute = _volume;
        await _player.setPlaybackRate(_playbackSpeed);
        await _player.setVolume(_volume);
      } catch (_) {
        // Keep the default playback speed/volume if settings cannot be read.
      }
      var duration = await _player.getDuration() ?? Duration.zero;
      for (var attempt = 0;
          duration == Duration.zero && attempt < 3;
          attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        duration = await _player.getDuration() ?? Duration.zero;
      }
      Duration saved = Duration(milliseconds: entry.pageNum);
      if (saved < Duration.zero) saved = Duration.zero;
      if (saved > duration && duration > Duration.zero) saved = duration;
      if (saved > Duration.zero) {
        try {
          await _player.seek(saved);
        } catch (e) {
          logger.w('Could not seek to saved audiobook position: $e');
        }
      }
      if (!mounted) return;
      setState(() {
        _imageUrl = entry.imagePath;
        _duration = duration;
        _position = saved;
        _lastSavedMs = saved.inMilliseconds;
        _loading = false;
      });
    } catch (e) {
      await _releaseStreamSession();
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
        _audioPath = '';
        _usingStreaming = false;
        _streamTotalBytes = 0;
        _isPlaying = false;
      });
    }
  }

  Future<void> _savePosition({
    bool finished = false,
    bool force = false,
  }) async {
    if (_audioPath.isEmpty) return;
    if (_saveInFlight) {
      _saveAgain = true;
      _pendingFinishedSave = _pendingFinishedSave || finished;
      return;
    }
    if (!finished && !force && _position.inMilliseconds == _lastSavedMs) {
      return;
    }
    _saveInFlight = true;
    try {
      final isar = Isar.getInstance();
      if (isar == null) return;
      final entry = await isar.entrys
          .where()
          .filter()
          .idEqualTo(widget.audioBookId)
          .findFirst();
      if (entry == null) return;
      if (_duration == Duration.zero) {
        try {
          final fetched = await _player.getDuration();
          if (fetched != null && fetched > Duration.zero) {
            _duration = fetched;
            if (mounted) setState(() {});
          }
        } catch (_) {}
      }
      final durationMs = _duration.inMilliseconds;
      final positionMs =
          _position.inMilliseconds < 0 ? 0 : _position.inMilliseconds;
      if (finished) {
        entry.progress = 100.0;
        entry.pageNum = durationMs > 0 ? durationMs : positionMs;
      } else {
        entry.pageNum = positionMs;
        if (durationMs > 0) {
          entry.progress =
              ((positionMs / durationMs) * 100).clamp(0.0, 100.0).toDouble();
        }
      }
      _lastSavedMs = positionMs;
      await isar.writeTxn(() async {
        await isar.entrys.put(entry);
      });
      unawaited(ReadingSyncController.instance.onProgressChanged(
        itemId: widget.audioBookId,
        percentage: entry.progress,
        position: '${entry.pageNum}',
        isFinished: finished || entry.progress >= 100,
      ));
    } catch (_) {
      // Saving progress must never interrupt playback.
    } finally {
      _saveInFlight = false;
      if (_saveAgain) {
        final finished = _pendingFinishedSave;
        _saveAgain = false;
        _pendingFinishedSave = false;
        unawaited(_savePosition(finished: finished, force: true));
      }
    }
  }

  Future<void> _togglePlay() async {
    if (_audioPath.isEmpty) return;
    if (_isPlaying) {
      await _player.pause();
      await _savePosition(force: true);
    } else {
      if (_duration > Duration.zero && _position >= _duration) {
        await _player.seek(Duration.zero);
        if (mounted) setState(() => _position = Duration.zero);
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
    await _savePosition(force: true);
  }

  Future<void> _seekTo(double milliseconds) async {
    if (_audioPath.isEmpty) return;
    var target = Duration(milliseconds: milliseconds.round());
    if (target < Duration.zero) target = Duration.zero;
    if (_duration > Duration.zero && target > _duration) target = _duration;
    await _player.seek(target);
    if (mounted) setState(() => _position = target);
    await _savePosition(force: true);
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

  Future<void> _setVolume(double value) async {
    final volume = value.clamp(0.0, 1.0).toDouble();
    if (mounted) {
      setState(() {
        _volume = volume;
        if (volume > 0) _volumeBeforeMute = volume;
      });
    }
    try {
      await _player.setVolume(volume);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(audioVolumePreference, volume);
    } catch (_) {
      // Keep the volume applied for this session even if persistence fails.
    }
  }

  Future<void> _toggleMute() async {
    if (_volume > 0.001) {
      _volumeBeforeMute = _volume;
      await _setVolume(0);
    } else {
      await _setVolume(_volumeBeforeMute > 0.001 ? _volumeBeforeMute : 1);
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
    if (key == LogicalKeyboardKey.f11) {
      unawaited(_toggleFullscreen());
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _tickTimer?.cancel();
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    unawaited(() async {
      await _savePosition(force: true);
      while (_saveInFlight) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await ReadingSessionTracker.instance.endSession();
    }());
    unawaited(_player.stop());
    unawaited(_player.dispose());
    unawaited(_releaseStreamSession());
    super.dispose();
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    double value;
    String unit;
    if (bytes < 1024 * 1024) {
      value = bytes / 1024;
      unit = 'KB';
    } else if (bytes < 1024 * 1024 * 1024) {
      value = bytes / (1024 * 1024);
      unit = 'MB';
    } else {
      value = bytes / (1024 * 1024 * 1024);
      unit = 'GB';
    }
    final fixed = value >= 100
        ? value.toStringAsFixed(0)
        : value >= 10
            ? value.toStringAsFixed(1)
            : value.toStringAsFixed(2);
    final trimmed =
        fixed.contains('.') ? fixed.replaceFirst(RegExp(r'\.?0+$'), '') : fixed;
    return '$trimmed $unit';
  }

  String _label(
    BuildContext context, {
    required String es,
    required String en,
  }) =>
      Localizations.localeOf(context).languageCode.toLowerCase() == 'es'
          ? es
          : en;

  String _format(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    final m = two(d.inMinutes.remainder(60));
    final s = two(d.inSeconds.remainder(60));
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  double get _progressFraction {
    if (_duration.inMilliseconds <= 0) return 0;
    return (_position.inMilliseconds / _duration.inMilliseconds)
        .clamp(0.0, 1.0)
        .toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final progressFraction = _progressFraction;
    final percent = (progressFraction * 100).round();
    final muted = _volume <= 0.001;
    final volumeIcon = muted
        ? Icons.volume_off_rounded
        : _volume < 0.5
            ? Icons.volume_down_rounded
            : Icons.volume_up_rounded;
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
          value: progressFraction,
          loading: _loading,
        ),
      ),
      body: _loading
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 16),
                    Text(
                      widget.preferStreaming
                          ? _label(
                              context,
                              es: 'Preparando el streaming...',
                              en: 'Preparing stream...',
                            )
                          : (loc?.loadingComic ?? 'Cargando tu libro...'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                  ],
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
                        Text(
                          _label(
                            context,
                            es: 'No se pudo reproducir el audiolibro',
                            en: 'Could not play this audiobook',
                          ),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            OutlinedButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: Text(loc?.cancel ?? 'Cancel'),
                            ),
                            FilledButton.icon(
                              key: const Key('audiobookRetryButton'),
                              onPressed: _retry,
                              icon: const Icon(Icons.refresh_rounded),
                              label: Text(_label(
                                context,
                                es: 'Reintentar',
                                en: 'Retry',
                              )),
                            ),
                          ],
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
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              alignment: WrapAlignment.center,
                              children: [
                                Chip(
                                  visualDensity: VisualDensity.compact,
                                  avatar: const Icon(Icons.headphones_rounded,
                                      size: 17),
                                  label: const Text('Audiobook'),
                                ),
                                Chip(
                                  visualDensity: VisualDensity.compact,
                                  avatar: Icon(
                                    _usingStreaming
                                        ? Icons.cloud_outlined
                                        : Icons.offline_pin_rounded,
                                    size: 17,
                                    color: _usingStreaming
                                        ? theme.colorScheme.primary
                                        : Colors.green,
                                  ),
                                  label: Text(
                                    _usingStreaming
                                        ? (_streamTotalBytes > 0
                                            ? '${_label(
                                                context,
                                                es: 'Streaming · caché local',
                                                en: 'Streaming · local cache',
                                              )} · ${_formatBytes(_streamTotalBytes)}'
                                            : _label(
                                                context,
                                                es: 'Streaming · caché local',
                                                en: 'Streaming · local cache',
                                              ))
                                        : _label(
                                            context,
                                            es: 'Descargado · sin conexión',
                                            en: 'Downloaded · offline',
                                          ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Slider(
                              key: const ValueKey('audiobookProgressSlider'),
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
                                  Text(
                                    loc?.percentRead(percent) ??
                                        '$percent% read',
                                    style:
                                        theme.textTheme.labelMedium?.copyWith(
                                      color: theme.colorScheme.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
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
                                  icon: const Icon(Icons.replay_30_rounded),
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
                            const SizedBox(height: 12),
                            Row(
                              children: [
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
                                    label: Text(context.l10n
                                        .speedValue('$_playbackSpeed')),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  tooltip: muted ? 'Unmute' : 'Mute',
                                  icon: Icon(volumeIcon),
                                  onPressed: _toggleMute,
                                ),
                                Expanded(
                                  child: Slider(
                                    key:
                                        const ValueKey('audiobookVolumeSlider'),
                                    value: _volume.clamp(0.0, 1.0).toDouble(),
                                    min: 0,
                                    max: 1,
                                    onChanged: _setVolume,
                                  ),
                                ),
                                SizedBox(
                                  width: 42,
                                  child: Text(
                                    '${(_volume * 100).round()}%',
                                    textAlign: TextAlign.end,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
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
