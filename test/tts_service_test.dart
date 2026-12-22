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
  group('sanitizeTextForSpeech', () {
    final punctuation = RegExp(r'''[!"#$%&()*+,\-./:;<=>?@\[\\\]^_{|}~¡¿«»“”„‟‹›°ºª·•…—–―−©®™¬¦¨]''');

    test('removes quotes, dashes, brackets and punctuation', () {
      const input = '«Hola, mundo!» —dijo ella... (después) [1] {ok}';
      final clean = sanitizeTextForSpeech(input);
      expect(clean, 'Hola mundo dijo ella después ok');
      expect(punctuation.hasMatch(clean), false);
    });

    test('never returns the raw WebView Promise "{}"', () {
      final clean = sanitizeTextForSpeech('{}');
      expect(clean, isEmpty);
      expect(sanitizeTextForSpeech('[object Object]'), 'object Object');
    });

    test('normalizes Spanish numbers, decimals and symbols', () {
      final clean = sanitizeTextForSpeech(
        r'El 3,14 % de 1.000 personas pagó 5 € y 2 $; & 10-20 °C.',
      );
      expect(clean, contains('3 coma 14 por ciento'));
      expect(clean, contains('1000 personas'));
      expect(clean, contains('5 euros'));
      expect(clean, contains('2 dólares'));
      expect(clean, contains('y'));
      expect(clean, contains('10 a 20 grados C'));
      expect(punctuation.hasMatch(clean), false);
    });

    test('expands common abbreviations and removes URLs/emails', () {
      final clean = sanitizeTextForSpeech(
        'La Sra. García y el Dr. Pérez visitaron EE. UU. Visita https://example.com o escribe a a@b.com.',
      );
      expect(clean, contains('señora García'));
      expect(clean, contains('doctor Pérez'));
      expect(clean, contains('Estados Unidos'));
      expect(clean, contains('enlace'));
      expect(clean, contains('correo electrónico'));
      expect(clean.contains('http'), false);
      expect(clean.contains('.'), false);
    });

    test('supports English abbreviations and decimal numbers', () {
      final clean = sanitizeTextForSpeech(
        'Mr. Smith paid 1,000 dollars and 2.5 euros, e.g. today.',
        language: 'en-US',
      );
      expect(clean, contains('Mister Smith'));
      expect(clean, contains('1000 dollars'));
      expect(clean, contains('2 point 5 euros'));
      expect(clean, contains('for example'));
      expect(punctuation.hasMatch(clean), false);
    });

    test('removes invisible characters, entities and markdown links', () {
      final clean = sanitizeTextForSpeech(
        'Ca\u00ADsa\u2060 &amp; [texto](https://x.y) \u00A0 fin\u200B.',
      );
      expect(clean, 'Casa y texto fin');
    });
  });

  group('splitTextForTts', () {
    test('returns empty for blank text', () {
      expect(splitTextForTts('   \n\n  '), isEmpty);
    });

    test('keeps short text in a single chunk without punctuation', () {
      expect(splitTextForTts('Hola mundo.'), ['Hola mundo']);
    });

    test('splits sentences and paragraphs into audiobook chunks', () {
      final chunks = splitTextForTts(
        '«Primera frase!» ¿Segunda frase?\n\nTercera frase…',
      );
      expect(chunks, ['Primera frase', 'Segunda frase', 'Tercera frase']);
    });

    test('builds pause metadata for commas, semicolons and sentence ends', () {
      final utterances = buildTtsUtterances(
        'Hola, mundo; adiós. Nueva frase.\n\nOtro párrafo.',
      );
      expect(utterances.map((u) => u.speechText).toList(),
          ['Hola', 'mundo', 'adiós', 'Nueva frase', 'Otro párrafo']);
      expect(utterances.map((u) => u.pauseKind).toList(), [
        TtsPauseKind.comma,
        TtsPauseKind.semicolon,
        TtsPauseKind.sentence,
        TtsPauseKind.paragraph,
        TtsPauseKind.sentence,
      ]);
      expect(utterances[0].pauseAfter, ttsCommaPause);
      expect(utterances[1].pauseAfter, ttsSemicolonPause);
      expect(utterances[2].pauseAfter, ttsSentencePause);
      expect(utterances[3].pauseAfter, ttsParagraphPause);
      // Clauses of the same sentence share the highlight sentence text/index.
      expect(utterances[0].sentenceText, 'Hola, mundo; adiós.');
      expect(utterances[1].sentenceText, 'Hola, mundo; adiós.');
      expect(utterances[0].sentenceIndex, utterances[2].sentenceIndex);
      expect(utterances[3].sentenceIndex, greaterThan(utterances[2].sentenceIndex));
      expect(utterances[4].paragraphIndex, greaterThan(utterances[3].paragraphIndex));
    });

    test('keeps decimal commas and abbreviations in one sentence', () {
      final utterances = buildTtsUtterances(
        'La Sra. García pagó 3,14 €. EE. UU. y el Dr. Pérez.',
      );
      expect(utterances.map((u) => u.speechText).toList(), [
        'La señora García pagó 3 coma 14 euros',
        'Estados Unidos y el doctor Pérez',
      ]);
      expect(utterances[0].sentenceText, 'La Sra. García pagó 3,14 €.');
      expect(utterances[1].sentenceText, 'EE. UU. y el Dr. Pérez.');
    });

    test('controller waits the punctuation pause before the next utterance',
        () async {
      final engine = FakeTtsEngine();
      final waits = <Duration>[];
      final controller = TtsController(
        engine: engine,
        autoInitialize: false,
        pauseWaiter: (d) async => waits.add(d),
      );
      await controller.initialize();
      await controller.speakText('Hola, mundo. Adiós.');
      expect(engine.spoken, ['Hola']);
      engine.complete();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(waits, [ttsCommaPause]);
      expect(engine.spoken, ['Hola', 'mundo']);
      engine.complete();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(waits, [ttsCommaPause, ttsSentencePause]);
      expect(engine.spoken, ['Hola', 'mundo', 'Adiós']);
      controller.dispose();
    });

    test('splits long text into chunks of at most maxChars without symbols',
        () {
      final sentence = 'Esta es una frase de prueba con varias palabras. ';
      final text = List.filled(40, sentence).join();
      final chunks = splitTextForTts(text, maxChars: 120);
      expect(chunks.length, 40);
      for (final chunk in chunks) {
        expect(chunk.length, lessThanOrEqualTo(120));
        expect(chunk.trim(), isNotEmpty);
        expect(chunk.contains('.'), false);
        expect(chunk.contains(','), false);
      }
      expect(chunks.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim(),
          text.replaceAll('.', '').replaceAll(RegExp(r'\s+'), ' ').trim());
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

    test('long sentence with clauses is split only when it exceeds limit', () {
      final chunks = splitTextForTts(
        'Uno, dos, tres, cuatro, cinco, seis, siete, ocho, nueve, diez.',
        maxChars: 40,
      );
      expect(chunks.length, greaterThan(1));
      for (final chunk in chunks) {
        expect(chunk.length, lessThanOrEqualTo(40));
        expect(RegExp(r'[,\d]').hasMatch(chunk.replaceAll(RegExp(r'\d'), '')),
            false);
      }
    });
  });

  group('TtsController', () {
    test('initializes with language, rate and voices', () async {
      final engine = FakeTtsEngine();
      final controller = TtsController(engine: engine, pauseWaiter: (_) async {});
      await controller.initialize();
      expect(controller.supported, true);
      expect(controller.voices.length, 2);
      expect(engine.languages, ['es-ES']);
      expect(engine.rates, [0.5]);
      controller.dispose();
    });

    test('reports unsupported platform clearly', () async {
      final controller = TtsController(engine: UnsupportedTtsEngine(), pauseWaiter: (_) async {});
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
          TtsController(engine: engine, autoInitialize: false, pauseWaiter: (_) async {});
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
          TtsController(engine: engine, autoInitialize: false, pauseWaiter: (_) async {});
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
          TtsController(engine: engine, autoInitialize: false, pauseWaiter: (_) async {});
      await controller.initialize();
      await controller.setLanguage('en-US');
      expect(controller.language, 'en-US');
      expect(engine.languages.last, 'en-US');
      await controller.setVoice('English Voice');
      expect(controller.selectedVoice, 'English Voice');
      expect(engine.selectedVoices.last, 'English Voice');
      await controller.setLanguage('fr-FR');
      expect(controller.selectedVoice, isNull);
      expect(engine.selectedVoices.last, isNull);
      await controller.setVoice('English Voice');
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
          TtsController(engine: engine, autoInitialize: false, pauseWaiter: (_) async {});
      await controller.initialize();
      await controller.speakText('Hola mundo');
      expect(controller.state, TtsPlaybackState.idle);
      expect(controller.error, contains('No se pudo reproducir'));
      controller.dispose();
    });

    test('sends sanitized speech text to the engine', () async {
      final engine = FakeTtsEngine();
      final controller =
          TtsController(engine: engine, autoInitialize: false, pauseWaiter: (_) async {});
      await controller.initialize();
      await controller.speakText('«Hola, mundo!» —dijo ella.');
      expect(controller.chunks, ['Hola', 'mundo', 'dijo ella']);
      expect(controller.currentUtterance!.sentenceText, '«Hola, mundo!»');
      expect(engine.spoken.first, 'Hola');
      engine.complete();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(engine.spoken, ['Hola', 'mundo']);
      engine.complete();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(engine.spoken, ['Hola', 'mundo', 'dijo ella']);
      await controller.speakText('{}');
      expect(controller.state, TtsPlaybackState.idle);
      expect(controller.error, contains('No hay texto'));
      controller.dispose();
    });
  });
}
