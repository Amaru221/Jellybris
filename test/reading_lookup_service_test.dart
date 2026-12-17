import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/services/reading_lookup_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LookupAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];
  ResponseBody Function(RequestOptions options)? handler;
  Object? throwError;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (throwError != null) {
      final error = throwError;
      if (error is DioException) {
        // Emulate Dio wrapping by throwing the same exception type.
        throw DioException(
          requestOptions: options,
          type: error.type,
          response: error.response,
          error: error.error,
        );
      }
      throw error!;
    }
    final fn = handler;
    if (fn == null) {
      return ResponseBody.fromString('{}', 200, headers: {
        Headers.contentTypeHeader: ['application/json'],
      });
    }
    return fn(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object data, {int status = 200}) {
  return ResponseBody.fromString(
    jsonEncode(data),
    status,
    headers: {
      Headers.contentTypeHeader: ['application/json'],
    },
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  ReadingLookupService newService(_LookupAdapter adapter,
      {SharedPreferences? prefs}) {
    final dio = Dio();
    dio.httpClientAdapter = adapter;
    return ReadingLookupService(dio: dio, prefs: prefs);
  }

  group('LookupSettings', () {
    test('defaults and serialization round-trip', () {
      const settings = LookupSettings();
      expect(settings.externalServicesEnabled, true);
      expect(settings.cacheEnabled, true);
      expect(settings.dictionaryLanguage, 'en');
      expect(settings.translationSource, 'es');
      expect(settings.translationTarget, 'en');
      expect(settings.wikipediaLanguage, 'es');
      final roundTrip = LookupSettings.fromJson(settings.toJson());
      expect(roundTrip.toJson(), settings.toJson());
    });

    test('parses stored preferences and normalizes unknown languages', () async {
      SharedPreferences.setMockInitialValues({
        lookupExternalEnabledPreference: false,
        lookupCacheEnabledPreference: false,
        lookupDictionaryLanguagePreference: 'fr',
        lookupTranslationSourcePreference: 'xx',
        lookupTranslationTargetPreference: 'de',
        lookupWikipediaLanguagePreference: 'IT',
      });
      final prefs = await SharedPreferences.getInstance();
      final settings = LookupSettings.fromPreferences(prefs);
      expect(settings.externalServicesEnabled, false);
      expect(settings.cacheEnabled, false);
      expect(settings.dictionaryLanguage, 'fr');
      expect(settings.translationSource, 'es');
      expect(settings.translationTarget, 'de');
      expect(settings.wikipediaLanguage, 'it');
    });

    test('saveToPreferences persists every field', () async {
      final prefs = await SharedPreferences.getInstance();
      const settings = LookupSettings(
        externalServicesEnabled: false,
        cacheEnabled: false,
        dictionaryLanguage: 'fr',
        translationSource: 'en',
        translationTarget: 'es',
        wikipediaLanguage: 'de',
      );
      await settings.saveToPreferences(prefs);
      final loaded = LookupSettings.fromPreferences(prefs);
      expect(loaded.toJson(), settings.toJson());
    });
  });

  group('ReadingLookupService', () {
    test('defines a word from the dictionary API', () async {
      final adapter = _LookupAdapter()
        ..handler = (options) => _json([
              {
                'word': 'book',
                'phonetic': '/bʊk/',
                'meanings': [
                  {
                    'partOfSpeech': 'noun',
                    'definitions': [
                      {
                        'definition': 'A written or printed work.',
                        'example': 'I read a book.',
                      },
                      {
                        'definition': 'A set of pages bound together.',
                      },
                    ],
                  },
                ],
              },
            ]);
      final service = newService(adapter);
      final result = await service.execute(
        LookupAction.define,
        'book',
        const LookupSettings(),
      );
      expect(adapter.requests.single.uri.toString(),
          contains('/api/v2/entries/en/book'));
      expect(result.action, LookupAction.define);
      expect(result.title, 'book');
      expect(result.subtitle, '/bʊk/');
      expect(result.entries.length, 2);
      expect(result.entries.first.heading, 'noun');
      expect(result.entries.first.example, 'I read a book.');
    });

    test('throws a clear error when no definition is found', () async {
      final adapter = _LookupAdapter()
        ..handler = (options) => _json({'title': 'No Definitions Found'}, status: 404);
      final service = newService(adapter);
      await expectLater(
        service.execute(
            LookupAction.define, 'zzzz', const LookupSettings()),
        throwsA(isA<LookupException>().having(
            (e) => e.message, 'message', contains('No se encontraron'))),
      );
    });

    test('translates text and parses matches and alternatives', () async {
      final adapter = _LookupAdapter()
        ..handler = (options) => _json({
              'responseStatus': 200,
              'responseData': {'translatedText': 'Hello world'},
              'matches': [
                {'segment': 'hola', 'translation': 'hello'},
                {'segment': 'mundo', 'translation': 'world'},
                {'segment': 'Hola mundo', 'translation': 'Hello world'},
              ],
            });
      final service = newService(adapter);
      final result = await service.execute(
        LookupAction.translate,
        'Hola mundo',
        const LookupSettings(),
      );
      final uri = adapter.requests.single.uri;
      expect(uri.host, 'api.mymemory.translated.net');
      expect(uri.queryParameters['q'], 'Hola mundo');
      expect(uri.queryParameters['langpair'], 'es|en');
      expect(result.translation, 'Hello world');
      expect(result.title, 'es → en');
      expect(result.entries.length, 2);
    });

    test('rejects translation when source and target are equal', () async {
      final service = newService(_LookupAdapter());
      await expectLater(
        service.execute(
          LookupAction.translate,
          'hola',
          const LookupSettings(translationSource: 'es', translationTarget: 'es'),
        ),
        throwsA(isA<LookupException>().having(
            (e) => e.message, 'message', contains('deben ser diferentes'))),
      );
    });

    test('looks up Wikipedia search then summary', () async {
      final adapter = _LookupAdapter()
        ..handler = (options) {
          if (options.uri.path.contains('api.php')) {
            return _json({
              'query': {
                'search': [
                  {'title': 'Quijote'}
                ]
              }
            });
          }
          return _json({
            'title': 'Quijote',
            'description': 'Novela de Cervantes',
            'extract': 'Don Quijote de la Mancha es una novela...',
            'content_urls': {
              'desktop': {'page': 'https://es.wikipedia.org/wiki/Quijote'}
            },
          });
        };
      final service = newService(adapter);
      final result = await service.execute(
        LookupAction.wikipedia,
        'quijote',
        const LookupSettings(),
      );
      expect(adapter.requests.length, 2);
      expect(adapter.requests.first.uri.host, 'es.wikipedia.org');
      expect(result.title, 'Quijote');
      expect(result.subtitle, 'Novela de Cervantes');
      expect(result.extract, contains('Don Quijote'));
      expect(result.articleUrl, 'https://es.wikipedia.org/wiki/Quijote');
    });

    test('wikipedia reports when no article is found', () async {
      final adapter = _LookupAdapter()
        ..handler = (options) => _json({
              'query': {
                'search': []
              }
            });
      final service = newService(adapter);
      await expectLater(
        service.execute(
            LookupAction.wikipedia, 'zzzz', const LookupSettings()),
        throwsA(isA<LookupException>().having(
            (e) => e.message, 'message', contains('No se encontró'))),
      );
    });

    test('reports offline errors clearly', () async {
      final adapter = _LookupAdapter()
        ..throwError = DioException(
          requestOptions: RequestOptions(path: '/'),
          type: DioExceptionType.connectionError,
        );
      final service = newService(adapter);
      await expectLater(
        service.execute(
            LookupAction.translate, 'hola', const LookupSettings()),
        throwsA(isA<LookupException>()
            .having((e) => e.offline, 'offline', true)
            .having((e) => e.message, 'message', contains('Sin conexión'))),
      );
    });

    test('does not make requests when external services are disabled',
        () async {
      final adapter = _LookupAdapter();
      final service = newService(adapter);
      await expectLater(
        service.execute(
          LookupAction.define,
          'book',
          const LookupSettings(externalServicesEnabled: false),
        ),
        throwsA(isA<LookupException>()
            .having((e) => e.disabled, 'disabled', true)
            .having((e) => e.message, 'message', contains('desactivados'))),
      );
      expect(adapter.requests, isEmpty);
    });

    test('caches results and serves them without new network calls',
        () async {
      final adapter = _LookupAdapter()
        ..handler = (options) => _json([
              {
                'word': 'book',
                'meanings': [
                  {
                    'partOfSpeech': 'noun',
                    'definitions': [
                      {'definition': 'A written work.'}
                    ],
                  }
                ],
              }
            ]);
      final service = newService(adapter);
      final first = await service.execute(
          LookupAction.define, 'book', const LookupSettings());
      expect(first.fromCache, false);
      expect(adapter.requests.length, 1);
      final second = await service.execute(
          LookupAction.define, 'book', const LookupSettings());
      expect(second.fromCache, true);
      expect(adapter.requests.length, 1);
      expect(second.entries.first.body, 'A written work.');

      // Cache can be disabled.
      final third = await service.execute(
        LookupAction.define,
        'book',
        const LookupSettings(cacheEnabled: false),
      );
      expect(third.fromCache, false);
      expect(adapter.requests.length, 2);
    });

    test('clearAllCache removes cached results', () async {
      final adapter = _LookupAdapter()
        ..handler = (options) => _json({
              'responseStatus': 200,
              'responseData': {'translatedText': 'Hello'},
              'matches': [],
            });
      final service = newService(adapter);
      await service.execute(
          LookupAction.translate, 'hola', const LookupSettings());
      await service.clearAllCache();
      final result = await service.execute(
          LookupAction.translate, 'hola', const LookupSettings());
      expect(result.fromCache, false);
      expect(adapter.requests.length, 2);
    });

    test('rejects empty selection without network calls', () async {
      final adapter = _LookupAdapter();
      final service = newService(adapter);
      await expectLater(
        service.execute(LookupAction.translate, '   ', const LookupSettings()),
        throwsA(isA<LookupException>().having(
            (e) => e.message, 'message', contains('No hay texto'))),
      );
      expect(adapter.requests, isEmpty);
    });
  });
}
