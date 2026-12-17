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

String _decodeHtmlEntities(String input) {
  return input.replaceAllMapped(
    RegExp(r'&(#x?[0-9a-fA-F]+|[a-zA-Z]+);'),
    (match) {
      final entity = match.group(1)!;
      switch (entity.toLowerCase()) {
        case 'nbsp':
          return ' ';
        case 'amp':
          return '&';
        case 'lt':
          return '<';
        case 'gt':
          return '>';
        case 'quot':
          return '"';
        case 'apos':
          return "'";
        default:
          if (entity.startsWith('#x') || entity.startsWith('#X')) {
            final code = int.tryParse(entity.substring(2), radix: 16);
            if (code != null) return String.fromCharCode(code);
          } else if (entity.startsWith('#')) {
            final code = int.tryParse(entity.substring(1));
            if (code != null) return String.fromCharCode(code);
          }
          return match.group(0)!;
      }
    },
  );
}

String _prepareSpeechText(String input, String language) {
  var s = input.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  s = _decodeHtmlEntities(s);
  s = s
      .replaceAll('\u00A0', ' ')
      .replaceAll('\u202F', ' ')
      .replaceAll('\u2007', ' ')
      .replaceAll('\u2009', ' ')
      .replaceAll('\u200A', ' ');
  s = s.replaceAll(RegExp(r'[\u00AD\u200B-\u200D\u2060\uFEFF]'), '');

  const ligatures = <String, String>{
    '\uFB00': 'ff',
    '\uFB01': 'fi',
    '\uFB02': 'fl',
    '\uFB03': 'ffi',
    '\uFB04': 'ffl',
    '\uFB05': 'st',
    '\uFB06': 'st',
  };
  ligatures.forEach((from, to) => s = s.replaceAll(from, to));

  const superscripts = <String, String>{
    '\u2070': '0',
    '\u00B9': '1',
    '\u00B2': '2',
    '\u00B3': '3',
    '\u2074': '4',
    '\u2075': '5',
    '\u2076': '6',
    '\u2077': '7',
    '\u2078': '8',
    '\u2079': '9',
  };
  superscripts.forEach((from, to) => s = s.replaceAll(from, to));

  // De-hyphenate words split across lines.
  s = s.replaceAllMapped(
    RegExp(r'(\w)-\n(\w)'),
    (m) => '${m.group(1)}${m.group(2)}',
  );

  // Markdown links/images: keep link text, drop URLs.
  s = s.replaceAllMapped(
      RegExp(r'!\[([^\]]*)\]\([^)]*\)'), (m) => m.group(1) ?? '');
  s = s.replaceAllMapped(
      RegExp(r'\[([^\]]+)\]\([^)]*\)'), (m) => m.group(1)!);

  // URLs and e-mail addresses are not read symbol by symbol.
  s = s.replaceAll(
    RegExp(r'\b(?:https?://|ftp://|www\.)\S+', caseSensitive: false),
    ' enlace ',
  );
  s = s.replaceAll(
    RegExp(r'\b[\w.+-]+@[\w-]+(?:\.[\w-]+)+\b'),
    ' correo electrónico ',
  );

  // Footnote markers such as [1] or [2-4].
  s = s.replaceAll(RegExp(r'\[\s*\d+(?:\s*[,–\-]\s*\d+)*\s*\]'), ' ');

  final lang = language.toLowerCase();
  final english = lang.startsWith('en');

  if (lang.startsWith('es') || lang.startsWith('ca') || lang.startsWith('pt')) {
    const spanishAbbreviations = <String, String>{
      r'\bEE\.\s*UU\.': 'Estados Unidos',
      r'\bEEUU\b': 'Estados Unidos',
      r'\bSra\.': 'señora',
      r'\bSrta\.': 'señorita',
      r'\bSr\.': 'señor',
      r'\bDra\.': 'doctora',
      r'\bDr\.': 'doctor',
      r'\bUds\.': 'ustedes',
      r'\bUd\.': 'usted',
      r'\bVds\.': 'ustedes',
      r'\bVd\.': 'usted',
      r'\bp\.\s*ej\.': 'por ejemplo',
      r'\betc\.': 'etcétera',
      r'\bn\.\s*[ºo°]': 'número',
      r'\bnúm\.': 'número',
      r'\bpág\.': 'página',
      r'\bcap\.': 'capítulo',
      r'\bvol\.': 'volumen',
      r'\bart\.': 'artículo',
      r'\bfig\.': 'figura',
      r'\baprox\.': 'aproximadamente',
      r'\bmáx\.': 'máximo',
      r'\bmín\.': 'mínimo',
      r'\bAvda\.': 'Avenida',
      r'\bAv\.': 'Avenida',
      r'\bTel\.': 'Teléfono',
    };
    spanishAbbreviations.forEach((pattern, replacement) {
      s = s.replaceAll(
          RegExp(pattern, caseSensitive: false), replacement);
    });
  } else if (english) {
    const englishAbbreviations = <String, String>{
      r'\bMr\.': 'Mister',
      r'\bMrs\.': 'Misses',
      r'\bMs\.': 'Miss',
      r'\bDr\.': 'Doctor',
      r'\bProf\.': 'Professor',
      r'\bSt\.': 'Saint',
      r'\bJr\.': 'Junior',
      r'\bSr\.': 'Senior',
      r'\be\.\s*g\.': 'for example',
      r'\bi\.\s*e\.': 'that is',
      r'\betc\.': 'etcetera',
      r'\bvs\.': 'versus',
      r'\bNo\.': 'Number',
    };
    englishAbbreviations.forEach((pattern, replacement) {
      s = s.replaceAll(
          RegExp(pattern, caseSensitive: false), replacement);
    });
  }

  // Symbols with a clear spoken meaning.
  s = s.replaceAll('%', english ? ' percent ' : ' por ciento ');
  s = s.replaceAll('&', english ? ' and ' : ' y ');
  s = s.replaceAll('+', english ? ' plus ' : ' más ');
  s = s.replaceAll('°', english ? ' degrees ' : ' grados ');
  s = s.replaceAll('€', ' euros ');
  s = s.replaceAll('£', ' libras ');
  s = s.replaceAll(r'$', english ? ' dollars ' : ' dólares ');
  s = s.replaceAll('@', ' arroba ');
  s = s.replaceAll('=', english ? ' equals ' : ' igual a ');
  s = s.replaceAll('×', english ? ' times ' : ' por ');
  s = s.replaceAll('÷', english ? ' divided by ' : ' entre ');
  s = s.replaceAll('≈', english ? ' approximately ' : ' aproximadamente ');
  s = s.replaceAll('±', english ? ' plus or minus ' : ' más menos ');
  s = s.replaceAll('→', english ? ' to ' : ' hacia ');
  s = s.replaceAll(RegExp(r'[•·●▪◦‣⁃]'), ' ');
  // Initials such as "J. R. R." must not become separate one-letter sentences.
  s = s.replaceAllMapped(
    RegExp(r'\b([A-ZÁÉÍÓÚÑ])\.(?=\s*[A-ZÁÉÍÓÚÑ])'),
    (m) => '${m.group(1)} ',
  );

  // Number separators: turn decimals into words before removing punctuation,
  // and drop thousands separators. This keeps "3,14" as "3 coma 14" instead
  // of "3 14".
  if (english) {
    s = s.replaceAllMapped(
        RegExp(r'(?<=\d),(?=\d{3}(?!\d))'), (_) => '');
    s = s.replaceAllMapped(
        RegExp(r'(?<=\d)\.(?=\d)'), (_) => ' point ');
    s = s.replaceAllMapped(
        RegExp(r'(?<=\d),(?=\d)'), (_) => ' comma ');
    s = s.replaceAllMapped(
        RegExp(r'(?<=\d)-(?=\d)'), (_) => ' to ');
  } else {
    s = s.replaceAllMapped(
        RegExp(r'(?<=\d)\.(?=\d{3}(?!\d))'), (_) => '');
    s = s.replaceAllMapped(
        RegExp(r'(?<=\d)\.(?=\d)'), (_) => ' punto ');
    s = s.replaceAllMapped(
        RegExp(r'(?<=\d),(?=\d)'), (_) => ' coma ');
    s = s.replaceAllMapped(
        RegExp(r'(?<=\d)-(?=\d)'), (_) => ' a ');
  }
  return s;
}

String _finishSpeechText(String input) {
  var s = input;
  // Apostrophes are removed without adding a space (don't -> dont).
  s = s.replaceAll(RegExp(r"['’‘‚‛`´]"), '');
  // Every remaining punctuation/symbol mark becomes a word separator.
  s = s.replaceAll(
    RegExp(
      r'''[!"#$%&()*+,\-./:;<=>?@\[\\\]^_{|}~¡¿«»“”„‟‹›°ºª·•‣⁃…‐‑‒–—―−©®™¬¦¨§¶†‡]''',
    ),
    ' ',
  );
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s;
}

/// Converts book text into speech-friendly text without punctuation marks,
/// quotes, dashes or symbols that TTS engines may read aloud (e.g. "coma",
/// "comillas", "llave que abre"). Numbers, decimals, abbreviations, URLs and
/// common symbols are normalised to natural spoken words.
String sanitizeTextForSpeech(String text, {String language = 'es'}) {
  if (text.trim().isEmpty) return '';
  return _finishSpeechText(_prepareSpeechText(text, language));
}

List<String> _splitSpeechSentences(String paragraph) {
  final result = <String>[];
  final buffer = StringBuffer();
  var i = 0;
  while (i < paragraph.length) {
    final ch = paragraph[i];
    buffer.write(ch);
    if (ch == '.' || ch == '!' || ch == '?' || ch == '…') {
      var j = i + 1;
      while (j < paragraph.length && '.!?…'.contains(paragraph[j])) {
        buffer.write(paragraph[j]);
        j++;
      }
      while (j < paragraph.length && '”"»’\')]'.contains(paragraph[j])) {
        buffer.write(paragraph[j]);
        j++;
      }
      final boundary =
          j >= paragraph.length || RegExp(r'\s').hasMatch(paragraph[j]);
      if (boundary) {
        final text = buffer.toString().trim();
        if (text.isNotEmpty) result.add(text);
        buffer.clear();
      }
      i = j;
      continue;
    }
    i++;
  }
  final rest = buffer.toString().trim();
  if (rest.isNotEmpty) result.add(rest);
  return result;
}

List<String> _splitSpeechClauses(String sentence) {
  final parts = <String>[];
  final buffer = StringBuffer();
  for (var i = 0; i < sentence.length; i++) {
    final ch = sentence[i];
    buffer.write(ch);
    if (ch == ',' || ch == ';' || ch == ':' || ch == '—' || ch == '–') {
      final text = buffer.toString().trim();
      if (text.isNotEmpty) parts.add(text);
      buffer.clear();
    }
  }
  final rest = buffer.toString().trim();
  if (rest.isNotEmpty) parts.add(rest);
  return parts.isEmpty ? [sentence] : parts;
}

/// Splits book text into audiobook-style speech chunks: paragraphs and
/// sentences become separate utterances (giving natural pauses) and each
/// chunk is sanitised with [sanitizeTextForSpeech].
List<String> splitTextForTts(
  String text, {
  int maxChars = 240,
  String language = 'es',
}) {
  final prepared = _prepareSpeechText(text, language);
  if (prepared.trim().isEmpty) return const [];
  final limit = maxChars < 40 ? 40 : maxChars;
  final chunks = <String>[];

  void addLongChunk(String raw) {
    final clean = _finishSpeechText(raw);
    if (clean.isEmpty) return;
    if (clean.length <= limit) {
      chunks.add(clean);
      return;
    }
    final words = clean.split(' ');
    var buffer = StringBuffer();
    for (final word in words) {
      if (word.length > limit) {
        if (buffer.isNotEmpty) {
          chunks.add(buffer.toString());
          buffer = StringBuffer();
        }
        var rest = word;
        while (rest.length > limit) {
          chunks.add(rest.substring(0, limit));
          rest = rest.substring(limit);
        }
        buffer.write(rest);
        continue;
      }
      if (buffer.isEmpty) {
        buffer.write(word);
      } else if (buffer.length + 1 + word.length <= limit) {
        buffer.write(' ');
        buffer.write(word);
      } else {
        chunks.add(buffer.toString());
        buffer = StringBuffer(word);
      }
    }
    if (buffer.isNotEmpty) chunks.add(buffer.toString());
  }

  final paragraphs = prepared
      .split(RegExp(r'\n\s*\n'))
      .map((p) => p.replaceAll(RegExp(r'\s*\n\s*'), ' ').trim())
      .where((p) => p.isNotEmpty);

  for (final paragraph in paragraphs) {
    final sentences = _splitSpeechSentences(paragraph);
    for (final sentence in sentences) {
      final cleanLength = _finishSpeechText(sentence).length;
      if (cleanLength == 0) continue;
      if (cleanLength <= limit) {
        chunks.add(_finishSpeechText(sentence));
        continue;
      }
      final clauses = _splitSpeechClauses(sentence);
      var buffer = StringBuffer();
      for (final clause in clauses) {
        final candidate = buffer.isEmpty ? clause : '$buffer $clause';
        if (_finishSpeechText(candidate).length <= limit) {
          buffer = StringBuffer(candidate);
        } else {
          if (buffer.isNotEmpty) {
            addLongChunk(buffer.toString());
            buffer = StringBuffer();
          }
          if (_finishSpeechText(clause).length <= limit) {
            buffer.write(clause);
          } else {
            addLongChunk(clause);
          }
        }
      }
      if (buffer.isNotEmpty) addLongChunk(buffer.toString());
    }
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
    final parts = splitTextForTts(text, language: language);
    if (parts.isEmpty) {
      state = TtsPlaybackState.idle;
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
