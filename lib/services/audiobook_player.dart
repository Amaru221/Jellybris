import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart' as legacy;
import 'package:just_audio/just_audio.dart' as just;

/// Audio player facade used by the app.
///
/// On Android, iOS and macOS playback goes through just_audio, which uses
/// ExoPlayer/Media3 on Android and AVPlayer on Apple platforms. Windows and
/// Linux keep using audioplayers.
class AppAudioPlayer {
  AppAudioPlayer._(this._legacy, this._just);

  factory AppAudioPlayer() {
    if (Platform.isAndroid || Platform.isIOS || Platform.isMacOS) {
      return AppAudioPlayer._(null, just.AudioPlayer());
    }
    return AppAudioPlayer._(legacy.AudioPlayer(), null);
  }

  final legacy.AudioPlayer? _legacy;
  final just.AudioPlayer? _just;

  Stream<bool> get onPlayingChanged {
    final player = _just;
    if (player != null) {
      return player.playerStateStream
          .map((state) =>
              state.playing &&
              state.processingState != just.ProcessingState.completed)
          .distinct();
    }
    return _legacy!.onPlayerStateChanged
        .map((state) => state == legacy.PlayerState.playing)
        .distinct();
  }

  Stream<Duration> get onDurationChanged {
    final player = _just;
    if (player != null) {
      return player.durationStream
          .where((duration) => duration != null && duration > Duration.zero)
          .cast<Duration>();
    }
    return _legacy!.onDurationChanged;
  }

  Stream<Duration> get onPositionChanged {
    final player = _just;
    if (player != null) return player.positionStream;
    return _legacy!.onPositionChanged;
  }

  Stream<void> get onComplete {
    final player = _just;
    if (player != null) {
      return player.processingStateStream
          .where((state) => state == just.ProcessingState.completed)
          .map<void>((_) {});
    }
    return _legacy!.onPlayerComplete;
  }

  Future<Duration?> getDuration() async {
    final player = _just;
    if (player != null) return player.duration;
    return _legacy!.getDuration();
  }

  Future<Duration> getCurrentPosition() async {
    final player = _just;
    if (player != null) return player.position;
    return await _legacy!.getCurrentPosition() ?? Duration.zero;
  }

  Future<void> setUrl(String url, {String? mimeType}) async {
    final player = _just;
    if (player != null) {
      await player.setUrl(url);
      return;
    }
    await _legacy!.setSource(
      legacy.UrlSource(url, mimeType: mimeType),
    );
  }

  Future<void> setFilePath(String path) async {
    final player = _just;
    if (player != null) {
      await player.setFilePath(path);
      return;
    }
    await _legacy!.setSource(legacy.DeviceFileSource(path));
  }

  Future<void> resume() async {
    final player = _just;
    if (player != null) {
      // just_audio's play() future completes when playback stops, so don't
      // await it from UI actions.
      unawaited(player.play().catchError((Object error) {
        // ignore: avoid_print
        print('Audio playback error: $error');
      }));
      return;
    }
    await _legacy!.resume();
  }

  Future<void> pause() async {
    final player = _just;
    if (player != null) {
      await player.pause();
      return;
    }
    await _legacy!.pause();
  }

  Future<void> stop() async {
    final player = _just;
    if (player != null) {
      await player.stop();
      return;
    }
    await _legacy!.stop();
  }

  Future<void> seek(Duration position) async {
    final player = _just;
    if (player != null) {
      await player.seek(position);
      return;
    }
    await _legacy!.seek(position);
  }

  Future<void> setPlaybackRate(double speed) async {
    final player = _just;
    if (player != null) {
      await player.setSpeed(speed);
      return;
    }
    await _legacy!.setPlaybackRate(speed);
  }

  Future<void> setVolume(double volume) async {
    final player = _just;
    if (player != null) {
      await player.setVolume(volume);
      return;
    }
    await _legacy!.setVolume(volume);
  }

  Future<void> dispose() async {
    final player = _just;
    if (player != null) {
      await player.dispose();
      return;
    }
    await _legacy!.dispose();
  }
}
