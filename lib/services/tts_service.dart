// Text-to-speech support (E8-T2).
//
// TtsController is platform independent and testable through TtsEngine.
// FlutterTtsEngine wraps flutter_tts (Android/iOS/macOS/Windows/Web); on
// platforms where the plugin is unavailable the controller reports a clear
// unsupported state and readers keep working normally.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String ttsRatePreference = 'ttsSpeechRate';
const String ttsLanguagePreference = 'ttsLanguage';
const String ttsVoicePreference = 'ttsVoice';

const double ttsMinRate = 0.5;
const double ttsMaxRate = 2.0;
const double ttsDefaultRate = 1.0;

const List<Map<String, String>> ttsLanguages = [
  {'code': 'es-ES', 'label': 'Español (España)'},
  {'code': 'es-MX', 'label': 'Español (México)'},
  {'code': 'en-US', 'label': 'English (US)'},
  {'code': 'en-GB', 'label': 'English (UK)'},
  {'code': 'fr-FR', 'label': 'Français'},
  {'code': 'de-DE', 'label': 'Deutsch'},
  {'code': 'it-IT', 'label': 'Italiano'},
  {'code': 'pt-BR', 'label': 'Português (Brasil)'},
  {'code': 'ca-ES', 'label': 'Català'},
  {'code': 'ru-RU', 'label': 'Русский'},
  {'code': 'ja-JP', 'label': '日本語'},
  {'code': 'zh-CN', 'label': '中文 (简体)'},
];

double normalizeTtsRate(Object? value) {
  final raw = value is num ? value.toDouble() : double.tryParse('$value');
  final rate = raw == null || raw.isNaN || raw.isInfinite ? ttsDefaultRate : raw;
  return ((rate.clamp(ttsMinRate, ttsMaxRate)) * 100).round() / 100;
}

class TtsVoice {
  final String name;
  final String locale;

  const TtsVoice({required this.name, required this.locale});

  @override
  bool operator ==(Object other) =>
      other is TtsVoice && name == other.name && locale == other.locale;

  @override
  int get hashCode => Object.hash(name, locale);

  @override
  String toString() => '$name ($locale)';
}

enum TtsPlaybackState { idle, speaking, paused }

/// Splits long book text into speakable chunks without cutting words.
List<String> splitTextForTts(String text, {int maxChars = 320}) {
  final normalized = text
      .replaceAll('\r\n', '\n')
      .replaceAll(RegExp(r'[ \t]+'), ' ')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
  if (normalized.isEmpty) return const [];
  final limit = maxChars < 40 ? 40 : maxChars;
  if (normalized.length <= limit) return [normalized];

  final chunks = <String>[];
  var rest = normalized;
  while (rest.isNotEmpty) {
    if (rest.length <= limit) {
      final tail = rest.trim();
      if (tail.isNotEmpty) chunks.add(tail);
      break;
    }
    var cut = -1;
    final window = rest.substring(0, limit + 1);
    // Prefer paragraph/sentence/word boundaries, in that order.
    for (final pattern in [
      RegExp(r'\n\s*\n'),
      RegExp(r'[.!?…](?=\s)'),
      RegExp(r'[;:](?=\s)'),
      RegExp(r'\s'),
    ]) {
      final matches = pattern.allMatches(window).toList();
      if (matches.isNotEmpty) {
        final match = matches.last;
        cut = match.end;
        break;
      }
    }
    if (cut <= 0) cut = limit;
    final chunk = rest.substring(0, cut).trim();
    if (chunk.isNotEmpty) chunks.add(chunk);
    rest = rest.substring(cut).trimLeft();
  }
  return chunks;
}

abstract class TtsEngine {
  Future<bool> isAvailable();
  Future<List<TtsVoice>> getVoices();
  Future<void> setVoice(String? voiceName);
  Future<void> setLanguage(String languageCode);
  Future<void> setPitch(double pitch);
  Future<void> setSpeechRate(double rate);
  Future<void> speak(String text);
  Future<void> pause();
  Future<void> stop();
  void setCompletionHandler(void Function() handler);
  void setErrorHandler(void Function(String message) handler);
}

/// Engine used on platforms/builds without a usable TTS backend.
class UnsupportedTtsEngine implements TtsEngine {
  @override
  Future<bool> isAvailable() async => false;
  @override
  Future<List<TtsVoice>> getVoices() async => const [];
  @override
  Future<void> setVoice(String? voiceName) async {}
  @override
  Future<void> setLanguage(String languageCode) async {}
  @override
  Future<void> setPitch(double pitch) async {}
  @override
  Future<void> setSpeechRate(double rate) async {}
  @override
  Future<void> speak(String text) async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> stop() async {}
  @override
  void setCompletionHandler(void Function() handler) {}
  @override
  void setErrorHandler(void Function(String message) handler) {}
}

class FlutterTtsEngine implements TtsEngine {
  final FlutterTts _tts = FlutterTts();
  bool _configured = false;
  bool _available = true;
  void Function()? _onComplete;
  void Function(String)? _onError;

  @override
  void setCompletionHandler(void Function() handler) {
    _onComplete = handler;
    _tts.setCompletionHandler(handler);
  }

  @override
  void setErrorHandler(void Function(String message) handler) {
    _onError = handler;
    _tts.setErrorHandler((message) => handler(message?.toString() ?? ''));
  }

  Future<void> _configure() async {
    if (_configured) return;
    _configured = true;
    try {
      await _tts.awaitSpeakCompletion(false);
      _tts.setStartHandler(() {});
      _tts.setCompletionHandler(() => _onComplete?.call());
      _tts.setCancelHandler(() {
        // Cancellation is initiated by stop()/pause(); completion is handled
        // by the controller state, so nothing to do here.
      });
      _tts.setErrorHandler((message) {
        _onError?.call(message?.toString() ?? 'TTS error');
      });
    } catch (e) {
      _available = false;
    }
  }

  @override
  Future<bool> isAvailable() async {
    await _configure();
    if (!_available) return false;
    try {
      final languages = await _tts.getLanguages;
      return languages is List;
    } catch (e) {
      _available = false;
      return false;
    }
  }

  @override
  Future<List<TtsVoice>> getVoices() async {
    try {
      final raw = await _tts.getVoices;
      if (raw is! List) return const [];
      final voices = <TtsVoice>[];
      for (final item in raw) {
        if (item is Map) {
          final name = (item['name'] ?? '').toString();
          final locale = (item['locale'] ?? item['language'] ?? '').toString();
          if (name.isNotEmpty) {
            voices.add(TtsVoice(name: name, locale: locale));
          }
        }
      }
      return voices;
    } catch (e) {
      return const [];
    }
  }

  @override
  Future<void> setVoice(String? voiceName) async {
    await _configure();
    try {
      if (voiceName == null || voiceName.isEmpty) {
        await _tts.clearVoice();
      } else {
        await _tts.setVoice({'name': voiceName});
      }
    } catch (_) {}
  }

  @override
  Future<void> setLanguage(String languageCode) async {
    await _configure();
    try {
      await _tts.setLanguage(languageCode);
    } catch (_) {}
  }

  @override
  Future<void> setPitch(double pitch) async {
    await _configure();
    try {
      await _tts.setPitch(pitch);
    } catch (_) {}
  }

  @override
  Future<void> setSpeechRate(double rate) async {
    await _configure();
    try {
      await _tts.setSpeechRate(rate);
    } catch (_) {}
  }

  @override
  Future<void> speak(String text) async {
    await _configure();
    await _tts.speak(text);
  }

  @override
  Future<void> pause() async {
    try {
      await _tts.pause();
    } catch (_) {}
  }

  @override
  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}

class TtsController extends ChangeNotifier {
  TtsController({TtsEngine? engine, bool autoInitialize = true})
      : _engine = engine ??
            (PlatformTtsHelper.isLinux
                ? UnsupportedTtsEngine()
                : FlutterTtsEngine()) {
    _engine.setCompletionHandler(_handleEngineComplete);
    _engine.setErrorHandler(_handleEngineError);
    if (autoInitialize) {
      unawaited(initialize());
    }
  }

  final TtsEngine _engine;

  TtsPlaybackState state = TtsPlaybackState.idle;
  bool initialized = false;
  bool supported = true;
  String? error;
  String language = 'es-ES';
  double rate = ttsDefaultRate;
  String? selectedVoice;
  List<TtsVoice> voices = const [];
  List<String> chunks = const [];
  int currentIndex = 0;
  String currentTitle = '';
  String get currentText =>
      chunks.isNotEmpty && currentIndex < chunks.length
          ? chunks[currentIndex]
          : '';

  bool get isSpeaking => state == TtsPlaybackState.speaking;
  bool get isPaused => state == TtsPlaybackState.paused;
  bool get isActive => state != TtsPlaybackState.idle;

  Future<void>? _initFuture;

  Future<void> initialize() {
    return _initFuture ??= _initializeInternal();
  }

  Future<void> _initializeInternal() async {
    if (initialized) return;
    initialized = true;
    try {
      final available = await _engine.isAvailable();
      supported = available;
      if (!available) {
        _notify();
        return;
      }
      await _engine.setLanguage(language);
      await _engine.setSpeechRate(rate * 0.5);
      await _engine.setPitch(1.0);
      voices = await _engine.getVoices();
      _notify();
    } catch (e) {
      supported = false;
      error = 'TTS no está disponible en este dispositivo.';
      _notify();
    }
  }

  Future<void> applyPreferences(SharedPreferences prefs) async {
    rate = normalizeTtsRate(prefs.getDouble(ttsRatePreference) ??
        prefs.get(ttsRatePreference) ??
        ttsDefaultRate);
    language = prefs.getString(ttsLanguagePreference) ?? language;
    selectedVoice = prefs.getString(ttsVoicePreference);
    await initialize();
    if (!supported) return;
    await _engine.setLanguage(language);
    await _engine.setSpeechRate(rate * 0.5);
    if (selectedVoice != null) await _engine.setVoice(selectedVoice);
    _notify();
  }

  Future<void> _savePreference(String key, Object value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (value is double) {
        await prefs.setDouble(key, value);
      } else {
        await prefs.setString(key, value.toString());
      }
    } catch (_) {}
  }

  Future<void> setLanguage(String code) async {
    language = code;
    error = null;
    await initialize();
    if (supported) {
      await _engine.setLanguage(code);
      if (selectedVoice != null) {
        await _engine.setVoice(selectedVoice);
      }
    }
    await _savePreference(ttsLanguagePreference, code);
    _notify();
  }

  Future<void> setVoice(String? name) async {
    selectedVoice = (name == null || name.isEmpty) ? null : name;
    await initialize();
    if (supported) await _engine.setVoice(selectedVoice);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (selectedVoice == null) {
        await prefs.remove(ttsVoicePreference);
      } else {
        await prefs.setString(ttsVoicePreference, selectedVoice!);
      }
    } catch (_) {}
    _notify();
  }

  Future<void> setRate(double value) async {
    rate = normalizeTtsRate(value);
    await initialize();
    if (supported) {
      await _engine.setSpeechRate(rate * 0.5);
    }
    await _savePreference(ttsRatePreference, rate);
    _notify();
  }

  /// Loads the given text queue and starts speaking from the first chunk.
  Future<void> speakText(String text, {String title = ''}) async {
    await initialize();
    if (!supported) {
      error = 'La lectura en voz alta no está disponible en esta plataforma.';
      _notify();
      return;
    }
    final parts = splitTextForTts(text);
    if (parts.isEmpty) {
      error = 'No hay texto para leer en voz alta.';
      _notify();
      return;
    }
    await _engine.stop();
    chunks = parts;
    currentIndex = 0;
    currentTitle = title;
    error = null;
    state = TtsPlaybackState.speaking;
    _notify();
    await _speakCurrent();
  }

  Future<void> _speakCurrent() async {
    if (chunks.isEmpty || currentIndex >= chunks.length) {
      state = TtsPlaybackState.idle;
      _notify();
      return;
    }
    state = TtsPlaybackState.speaking;
    _notify();
    try {
      await _engine.speak(chunks[currentIndex]);
    } catch (e) {
      error = 'No se pudo reproducir la voz: $e';
      state = TtsPlaybackState.idle;
      _notify();
    }
  }

  Future<void> pause() async {
    if (state != TtsPlaybackState.speaking) return;
    state = TtsPlaybackState.paused;
    _notify();
    try {
      await _engine.pause();
    } catch (_) {}
  }

  Future<void> resume() async {
    if (state != TtsPlaybackState.paused) return;
    state = TtsPlaybackState.speaking;
    _notify();
    // Most TTS engines cannot resume a paused utterance; restart the current
    // chunk for consistent behavior across platforms.
    await _speakCurrent();
  }

  Future<void> stop() async {
    state = TtsPlaybackState.idle;
    error = null;
    currentIndex = 0;
    _notify();
    try {
      await _engine.stop();
    } catch (_) {}
  }

  Future<void> skipNext() async {
    if (chunks.isEmpty) return;
    if (currentIndex >= chunks.length - 1) {
      await stop();
      return;
    }
    currentIndex++;
    await _engine.stop();
    await _speakCurrent();
  }

  Future<void> skipPrevious() async {
    if (chunks.isEmpty) return;
    if (currentIndex > 0) currentIndex--;
    await _engine.stop();
    await _speakCurrent();
  }

  Future<void> togglePlayPause() async {
    if (state == TtsPlaybackState.speaking) {
      await pause();
    } else if (state == TtsPlaybackState.paused) {
      await resume();
    }
  }

  void _handleEngineComplete() {
    if (state != TtsPlaybackState.speaking) return;
    if (currentIndex < chunks.length - 1) {
      currentIndex++;
      unawaited(_speakCurrent());
    } else {
      state = TtsPlaybackState.idle;
      currentIndex = 0;
      _notify();
    }
  }

  void _handleEngineError(String message) {
    error = message.isEmpty ? 'Error de TTS' : message;
    state = TtsPlaybackState.idle;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    try {
      _engine.stop();
    } catch (_) {}
    super.dispose();
  }
}

/// Isolated platform check so tests can run on a VM without dart:io mocks.
class PlatformTtsHelper {
  static bool get isLinux {
    try {
      return !kIsWeb && defaultTargetPlatform == TargetPlatform.linux;
    } catch (_) {
      return false;
    }
  }
}
