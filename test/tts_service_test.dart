import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/services/tts_service.dart';

class FakeTtsEngine implements TtsEngine {
  bool available;
  List<TtsVoice> voices;
  final List<String> spoken = [];
  final List<String> languages = [];
  final List<double> rates = [];
  final List<String?> selectedVoices = [];
  bool paused = false;
  bool stopped = false;
  bool failSpeak = false;
  void Function()? _onComplete;
  void Function(String)? _onError;

  FakeTtsEngine({
    this.available = true,
    this.voices = const [
      TtsVoice(name: 'Spanish Voice', locale: 'es-ES'),
      TtsVoice(name: 'English Voice', locale: 'en-US'),
    ],
  });

  void complete() => _onComplete?.call();

  void emitError(String message) => _onError?.call(message);

  @override
  Future<bool> isAvailable() async => available;
  @override
  Future<List<TtsVoice>> getVoices() async => voices;
  @override
  Future<void> setVoice(String? voiceName) async =>
      selectedVoices.add(voiceName);
  @override
  Future<void> setLanguage(String languageCode) async =>
      languages.add(languageCode);
  @override
  Future<void> setPitch(double pitch) async {}
  @override
  Future<void> setSpeechRate(double rate) async => rates.add(rate);
  @override
  Future<void> speak(String text) async {
    if (failSpeak) throw StateError('engine failure');
    spoken.add(text);
  }

  @override
  Future<void> pause() async => paused = true;
  @override
  Future<void> stop() async => stopped = true;
  @override
  void setCompletionHandler(void Function() handler) => _onComplete = handler;
  @override
  void setErrorHandler(void Function(String message) handler) =>
      _onError = handler;
}

void main() {
  group('splitTextForTts', () {
    test('returns empty for blank text', () {
      expect(splitTextForTts('   \n\n  '), isEmpty);
    });

    test('keeps short text in a single chunk', () {
      expect(splitTextForTts('Hola mundo.'), ['Hola mundo.']);
    });

    test('splits long text at sentence boundaries without losing content',
        () {
      final sentence = 'Esta es una frase de prueba con varias palabras. ';
      final text = List.filled(40, sentence).join();
      final chunks = splitTextForTts(text, maxChars: 120);
      expect(chunks.length, greaterThan(1));
      for (final chunk in chunks) {
        expect(chunk.length, lessThanOrEqualTo(121));
        expect(chunk.trim(), isNotEmpty);
      }
      expect(chunks.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim(),
          text.replaceAll(RegExp(r'\s+'), ' ').trim());
      expect(chunks.every((c) => c.endsWith('.')), true);
    });

    test('normalizes whitespace and prefers word boundaries', () {
      final text = 'palabra ' * 60;
      final chunks = splitTextForTts(text, maxChars: 50);
      expect(chunks.length, greaterThan(1));
      for (final chunk in chunks) {
        expect(chunk.length, lessThanOrEqualTo(50));
        expect(chunk.startsWith(' '), false);
      }
    });
  });

  group('TtsController', () {
    test('initializes with language, rate and voices', () async {
      final engine = FakeTtsEngine();
      final controller = TtsController(engine: engine);
      await controller.initialize();
      expect(controller.supported, true);
      expect(controller.voices.length, 2);
      expect(engine.languages, ['es-ES']);
      expect(engine.rates, [0.5]);
      controller.dispose();
    });

    test('reports unsupported platform clearly', () async {
      final controller = TtsController(engine: UnsupportedTtsEngine());
      await controller.initialize();
      expect(controller.supported, false);
      await controller.speakText('Hola');
      expect(controller.state, TtsPlaybackState.idle);
      expect(controller.error, isNotNull);
      controller.dispose();
    });

    test('speaks text in chunks and advances on completion', () async {
      final engine = FakeTtsEngine();
      final controller =
          TtsController(engine: engine, autoInitialize: false);
      await controller.initialize();
      final text = List.filled(30, 'Frase de prueba para la voz. ').join();
      await controller.speakText(text, title: 'Capítulo 1');
      expect(controller.state, TtsPlaybackState.speaking);
      expect(controller.chunks.length, greaterThan(1));
      expect(controller.currentTitle, 'Capítulo 1');
      expect(engine.spoken.length, 1);
      expect(engine.spoken.first, controller.chunks.first);

      engine.complete();
      await Future<void>.delayed(Duration.zero);
      expect(controller.currentIndex, 1);
      expect(engine.spoken.length, 2);

      // Finish remaining chunks.
      while (controller.currentIndex < controller.chunks.length - 1) {
        engine.complete();
        await Future<void>.delayed(Duration.zero);
      }
      engine.complete();
      await Future<void>.delayed(Duration.zero);
      expect(controller.state, TtsPlaybackState.idle);
      controller.dispose();
    });

    test('pause, resume, skip and stop control playback', () async {
      final engine = FakeTtsEngine();
      final controller =
          TtsController(engine: engine, autoInitialize: false);
      await controller.initialize();
      var text = '';
      for (var i = 0; i < 12; i++) {
        text += 'Oración número $i con suficientes palabras para separar. ';
      }
      await controller.speakText(text, title: 'Libro');
      expect(controller.state, TtsPlaybackState.speaking);

      await controller.pause();
      expect(controller.state, TtsPlaybackState.paused);
      expect(engine.paused, true);

      await controller.resume();
      expect(controller.state, TtsPlaybackState.speaking);

      final beforeSkip = controller.currentIndex;
      await controller.skipNext();
      expect(controller.currentIndex, beforeSkip + 1);
      await controller.skipPrevious();
      expect(controller.currentIndex, beforeSkip);

      await controller.stop();
      expect(controller.state, TtsPlaybackState.idle);
      controller.dispose();
    });

    test('changes language, voice and rate and clamps rate', () async {
      final engine = FakeTtsEngine();
      final controller =
          TtsController(engine: engine, autoInitialize: false);
      await controller.initialize();
      await controller.setLanguage('en-US');
      expect(controller.language, 'en-US');
      expect(engine.languages.last, 'en-US');
      await controller.setVoice('English Voice');
      expect(controller.selectedVoice, 'English Voice');
      expect(engine.selectedVoices.last, 'English Voice');
      await controller.setVoice(null);
      expect(controller.selectedVoice, isNull);
      await controller.setRate(99);
      expect(controller.rate, ttsMaxRate);
      expect(engine.rates.last, ttsMaxRate * 0.5);
      await controller.setRate(0.01);
      expect(controller.rate, ttsMinRate);
      controller.dispose();
    });

    test('handles engine errors and empty text', () async {
      final engine = FakeTtsEngine()..failSpeak = true;
      final controller =
          TtsController(engine: engine, autoInitialize: false);
      await controller.initialize();
      await controller.speakText('Hola mundo');
      expect(controller.state, TtsPlaybackState.idle);
      expect(controller.error, contains('No se pudo reproducir'));
      controller.dispose();
    });
  });
}
