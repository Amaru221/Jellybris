// Compact read-along audio player used inside the PDF, EPUB and comic readers.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/reader_settings.dart';
import 'package:jellybris/services/audiobook_player.dart';
import 'package:jellybris/services/reader_settings_controller.dart';
import 'package:jellybris/variables.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AudioPlayerWidget extends StatefulWidget {
  final String audioPath;
  final bool isPlaying;
  final double progress;
  final Function() onAudioPickerPressed;

  const AudioPlayerWidget({
    super.key,
    required this.audioPath,
    required this.isPlaying,
    required this.progress,
    required this.onAudioPickerPressed,
  });

  @override
  State<AudioPlayerWidget> createState() => _AudioPlayerWidgetState();
}

class _AudioPlayerWidgetState extends State<AudioPlayerWidget> {
  final AppAudioPlayer _player = AppAudioPlayer();
  final List<StreamSubscription> _subscriptions = [];
  Timer? _timer;
  String _audioId = '';
  String _sourcePath = '';
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _speed = 1.0;

  @override
  void initState() {
    super.initState();
    _subscriptions.add(_player.onPlayingChanged.listen((playing) {
      if (!mounted) return;
      setState(() => _isPlaying = playing);
    }));
    _subscriptions.add(_player.onDurationChanged.listen((duration) {
      if (!mounted) return;
      setState(() => _duration = duration);
    }));
    _subscriptions.add(_player.onPositionChanged.listen((position) {
      if (!mounted) return;
      setState(() => _position = position);
    }));
    _timer =
        Timer.periodic(const Duration(seconds: 10), (_) => _savePosition());
    _prepare(widget.audioPath);
  }

  @override
  void didUpdateWidget(covariant AudioPlayerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audioPath != widget.audioPath) {
      _prepare(widget.audioPath);
    }
  }

  Future<void> _prepare(String path) async {
    if (path.isEmpty || path == _sourcePath) return;
    try {
      await _player.stop();
      _sourcePath = path;
      final isar = Isar.getInstance();
      Entry? entry;
      if (isar != null) {
        entry = await isar.entrys
            .where()
            .filter()
            .filePathEqualTo(path)
            .findFirst();
      }
      _audioId = entry?.id ?? '';
      final savedMilliseconds = entry?.pageNum ?? 0;
      await _player.setFilePath(path);
      try {
        final prefs = await SharedPreferences.getInstance();
        final settings = _audioId.isEmpty
            ? ReaderSettings.fromPreferences(prefs)
            : await ReaderSettingsController.instance
                .resolveSettingsForBook(prefs, _audioId);
        _speed = settings.audioPlaybackSpeed;
        await _player.setPlaybackRate(_speed);
      } catch (_) {
        // Keep the default playback speed if settings cannot be read.
      }
      final duration = await _player.getDuration() ?? Duration.zero;
      var position = Duration(milliseconds: savedMilliseconds);
      if (position > duration && duration > Duration.zero) position = duration;
      if (position > Duration.zero) await _player.seek(position);
      if (!mounted) return;
      setState(() {
        _duration = duration;
        _position = position;
      });
    } catch (e) {
      logger.w('Read-along audio could not be loaded: $e');
    }
  }

  Future<void> _savePosition() async {
    if (_audioId.isEmpty) return;
    final isar = Isar.getInstance();
    if (isar == null) return;
    final entry = await isar.entrys.where().idEqualTo(_audioId).findFirst();
    if (entry == null) return;
    entry.pageNum = _position.inMilliseconds;
    await isar.writeTxn(() async {
      await isar.entrys.put(entry);
    });
  }

  Future<void> _toggle() async {
    if (_isPlaying) {
      await _player.pause();
      await _savePosition();
    } else {
      if (_sourcePath.isEmpty) return;
      await _player.resume();
    }
  }

  Future<void> _seek(double milliseconds) async {
    final target = Duration(milliseconds: milliseconds.round());
    await _player.seek(target);
    if (mounted) setState(() => _position = target);
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _savePosition();
    _player.stop();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final max = _duration.inMilliseconds > 0
        ? _duration.inMilliseconds.toDouble()
        : 1.0;
    final value = _position.inMilliseconds.clamp(0, max.round()).toDouble();
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: theme.dividerTheme.color ?? Colors.grey),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showSlider = constraints.maxWidth > 420;
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: _isPlaying ? 'Pause' : 'Play',
                padding: EdgeInsets.zero,
                icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
                onPressed: _toggle,
              ),
              if (showSlider)
                Expanded(
                  child: Slider(
                    value: value,
                    max: max,
                    onChanged: _duration.inMilliseconds > 0
                        ? (v) => setState(
                            () => _position = Duration(milliseconds: v.round()))
                        : null,
                    onChangeEnd: _seek,
                  ),
                )
              else
                const SizedBox(width: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '${_fmt(_position)} / ${_fmt(_duration)}',
                  style: theme.textTheme.labelSmall,
                ),
              ),
              IconButton(
                tooltip: 'Choose audio file',
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.audiotrack),
                onPressed: widget.onAudioPickerPressed,
              ),
              PopupMenuButton<double>(
                tooltip: 'Playback speed',
                initialValue: _speed,
                onSelected: (speed) async {
                  setState(() => _speed = speed);
                  await _player.setPlaybackRate(speed);
                  try {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setDouble(audioPlaybackSpeedPreference, speed);
                    await ReaderSettingsController.instance
                        .markLocalSettingsChanged(prefs);
                  } catch (_) {
                    // The player speed still applies for this session.
                  }
                },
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
                    PopupMenuItem(value: speed, child: Text('${speed}x')),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text('${_speed}x',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
