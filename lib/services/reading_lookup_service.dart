// Dictionary, translation and Wikipedia lookups for selected text (E8-T3).
//
// All external calls go through Dio and can be disabled by the user in
// Settings. Results are cached in memory (and optionally in SharedPreferences)
// and offline failures are reported with a clear message.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jellybris/variables.dart';

const String lookupExternalEnabledPreference = 'lookupExternalEnabled';
const String lookupCacheEnabledPreference = 'lookupCacheEnabled';
const String lookupDictionaryLanguagePreference = 'lookupDictionaryLanguage';
const String lookupTranslationSourcePreference = 'lookupTranslationSource';
const String lookupTranslationTargetPreference = 'lookupTranslationTarget';
const String lookupWikipediaLanguagePreference = 'lookupWikipediaLanguage';
const String lookupCacheStorageKey = 'readingLookupCache:v1';
const int lookupMaxCacheEntries = 80;

const List<Map<String, String>> lookupLanguages = [
  {'code': 'es', 'label': 'Español'},
  {'code': 'en', 'label': 'English'},
  {'code': 'fr', 'label': 'Français'},
  {'code': 'de', 'label': 'Deutsch'},
  {'code': 'it', 'label': 'Italiano'},
  {'code': 'pt', 'label': 'Português'},
  {'code': 'ca', 'label': 'Català'},
  {'code': 'ru', 'label': 'Русский'},
  {'code': 'ja', 'label': '日本語'},
  {'code': 'zh', 'label': '中文'},
];

enum LookupAction { define, translate, wikipedia }

extension LookupActionX on LookupAction {
  String get label {
    switch (this) {
      case LookupAction.define:
        return 'Definir';
      case LookupAction.translate:
        return 'Traducir';
      case LookupAction.wikipedia:
        return 'Buscar en Wikipedia';
    }
  }

  String get dialogTitle {
    switch (this) {
      case LookupAction.define:
        return 'Definición';
      case LookupAction.translate:
        return 'Traducción';
      case LookupAction.wikipedia:
        return 'Wikipedia';
    }
  }
}

const List<LookupAction> lookupSelectionActions = [
  LookupAction.define,
  LookupAction.translate,
  LookupAction.wikipedia,
];

class LookupSettings {
  final bool externalServicesEnabled;
  final bool cacheEnabled;
  final String dictionaryLanguage;
  final String translationSource;
  final String translationTarget;
  final String wikipediaLanguage;

  const LookupSettings({
    this.externalServicesEnabled = true,
    this.cacheEnabled = true,
    this.dictionaryLanguage = 'en',
    this.translationSource = 'es',
    this.translationTarget = 'en',
    this.wikipediaLanguage = 'es',
  });

  factory LookupSettings.fromPreferences(SharedPreferences prefs) {
    return LookupSettings(
      externalServicesEnabled:
          prefs.getBool(lookupExternalEnabledPreference) ?? true,
      cacheEnabled: prefs.getBool(lookupCacheEnabledPreference) ?? true,
      dictionaryLanguage: normalizeLookupLanguage(
          prefs.getString(lookupDictionaryLanguagePreference), 'en'),
      translationSource: normalizeLookupLanguage(
          prefs.getString(lookupTranslationSourcePreference), 'es'),
      translationTarget: normalizeLookupLanguage(
          prefs.getString(lookupTranslationTargetPreference), 'en'),
      wikipediaLanguage: normalizeLookupLanguage(
          prefs.getString(lookupWikipediaLanguagePreference), 'es'),
    );
  }

  factory LookupSettings.fromJson(Map<String, dynamic> json) {
    return LookupSettings(
      externalServicesEnabled: json['externalServicesEnabled'] != false,
      cacheEnabled: json['cacheEnabled'] != false,
      dictionaryLanguage:
          normalizeLookupLanguage(json['dictionaryLanguage'], 'en'),
      translationSource:
          normalizeLookupLanguage(json['translationSource'], 'es'),
      translationTarget:
          normalizeLookupLanguage(json['translationTarget'], 'en'),
      wikipediaLanguage:
          normalizeLookupLanguage(json['wikipediaLanguage'], 'es'),
    );
  }

  Map<String, dynamic> toJson() => {
        'externalServicesEnabled': externalServicesEnabled,
        'cacheEnabled': cacheEnabled,
        'dictionaryLanguage': dictionaryLanguage,
        'translationSource': translationSource,
        'translationTarget': translationTarget,
        'wikipediaLanguage': wikipediaLanguage,
      };

  Future<void> saveToPreferences(SharedPreferences prefs) async {
    await prefs.setBool(
        lookupExternalEnabledPreference, externalServicesEnabled);
    await prefs.setBool(lookupCacheEnabledPreference, cacheEnabled);
    await prefs.setString(
        lookupDictionaryLanguagePreference, dictionaryLanguage);
    await prefs.setString(
        lookupTranslationSourcePreference, translationSource);
    await prefs.setString(
        lookupTranslationTargetPreference, translationTarget);
    await prefs.setString(
        lookupWikipediaLanguagePreference, wikipediaLanguage);
  }

  LookupSettings copyWith({
    bool? externalServicesEnabled,
    bool? cacheEnabled,
    String? dictionaryLanguage,
    String? translationSource,
    String? translationTarget,
    String? wikipediaLanguage,
  }) {
    return LookupSettings(
      externalServicesEnabled:
          externalServicesEnabled ?? this.externalServicesEnabled,
      cacheEnabled: cacheEnabled ?? this.cacheEnabled,
      dictionaryLanguage: dictionaryLanguage ?? this.dictionaryLanguage,
      translationSource: translationSource ?? this.translationSource,
      translationTarget: translationTarget ?? this.translationTarget,
      wikipediaLanguage: wikipediaLanguage ?? this.wikipediaLanguage,
    );
  }
}

String normalizeLookupLanguage(Object? value, String fallback) {
  final code = value?.toString().trim().toLowerCase() ?? '';
  for (final lang in lookupLanguages) {
    if (lang['code'] == code) return code;
  }
  return fallback;
}

String lookupLanguageLabel(String code) {
  for (final lang in lookupLanguages) {
    if (lang['code'] == code) return lang['label']!;
  }
  return code;
}

class LookupEntry {
  final String heading;
  final String body;
  final String? example;

  const LookupEntry({
    required this.heading,
    required this.body,
    this.example,
  });

  Map<String, dynamic> toJson() => {
        'heading': heading,
        'body': body,
        if (example != null) 'example': example,
      };

  factory LookupEntry.fromJson(Map<String, dynamic> json) => LookupEntry(
        heading: (json['heading'] ?? '').toString(),
        body: (json['body'] ?? '').toString(),
        example: json['example']?.toString(),
      );
}

class LookupResult {
  final LookupAction action;
  final String query;
  final String? title;
  final String? subtitle;
  final List<LookupEntry> entries;
  final String? translation;
  final String? extract;
  final String? articleUrl;
  final bool fromCache;

  const LookupResult({
    required this.action,
    required this.query,
    this.title,
    this.subtitle,
    this.entries = const [],
    this.translation,
    this.extract,
    this.articleUrl,
    this.fromCache = false,
  });

  LookupResult copyWith({bool? fromCache}) => LookupResult(
        action: action,
        query: query,
        title: title,
        subtitle: subtitle,
        entries: entries,
        translation: translation,
        extract: extract,
        articleUrl: articleUrl,
        fromCache: fromCache ?? this.fromCache,
      );

  Map<String, dynamic> toJson() => {
        'action': action.name,
        'query': query,
        if (title != null) 'title': title,
        if (subtitle != null) 'subtitle': subtitle,
        'entries': entries.map((e) => e.toJson()).toList(),
        if (translation != null) 'translation': translation,
        if (extract != null) 'extract': extract,
        if (articleUrl != null) 'articleUrl': articleUrl,
      };

  factory LookupResult.fromJson(Map<String, dynamic> json) {
    final actionName = json['action']?.toString() ?? '';
    final action = LookupAction.values.firstWhere(
      (a) => a.name == actionName,
      orElse: () => LookupAction.define,
    );
    final entries = <LookupEntry>[];
    final rawEntries = json['entries'];
    if (rawEntries is List) {
      for (final item in rawEntries) {
        if (item is Map) {
          entries.add(LookupEntry.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return LookupResult(
      action: action,
      query: json['query']?.toString() ?? '',
      title: json['title']?.toString(),
      subtitle: json['subtitle']?.toString(),
      entries: entries,
      translation: json['translation']?.toString(),
      extract: json['extract']?.toString(),
      articleUrl: json['articleUrl']?.toString(),
      fromCache: true,
    );
  }
}

class LookupException implements Exception {
  final String message;
  final bool offline;
  final bool disabled;

  const LookupException(this.message, {this.offline = false, this.disabled = false});

  @override
  String toString() => message;
}

class ReadingLookupService {
  ReadingLookupService({Dio? dio, SharedPreferences? prefs, this.cacheStorage})
      : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 12),
              receiveTimeout: const Duration(seconds: 15),
              headers: {'Accept': 'application/json'},
            )),
        _prefs = prefs;

  final Dio _dio;
  SharedPreferences? _prefs;
  /// Optional persistent cache store; defaults to SharedPreferences.
  final Future<Map<String, String>?> Function()? cacheStorage;
  final Map<String, LookupResult> _memoryCache = {};
  final Map<String, String> _diskCache = {};
  bool _diskLoaded = false;
  Future<SharedPreferences>? _prefsFuture;

  Future<SharedPreferences> _getPrefs() async {
    return _prefs ??= await (_prefsFuture ??= SharedPreferences.getInstance());
  }

  Future<void> _ensureDiskCache() async {
    if (_diskLoaded) return;
    _diskLoaded = true;
    try {
      if (cacheStorage != null) {
        final entries = await cacheStorage!();
        if (entries != null) _diskCache.addAll(entries);
        return;
      }
      final prefs = await _getPrefs();
      final raw = prefs.getString(lookupCacheStorageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          decoded.forEach((key, value) {
            _diskCache[key.toString()] = value.toString();
          });
        }
      }
    } catch (e) { logger.w('Swallowed error in reading_lookup_service.dart: $e'); }
  }

  Future<void> _persistDiskCache() async {
    try {
      if (cacheStorage != null) return;
      final prefs = await _getPrefs();
      await prefs.setString(lookupCacheStorageKey, jsonEncode(_diskCache));
    } catch (e) { logger.w('Swallowed error in reading_lookup_service.dart: $e'); }
  }

  String _cacheKey(LookupAction action, String query, LookupSettings settings) {
    switch (action) {
      case LookupAction.define:
        return 'define|${settings.dictionaryLanguage}|${query.toLowerCase()}';
      case LookupAction.translate:
        return 'translate|${settings.translationSource}>${settings.translationTarget}|${query.toLowerCase()}';
      case LookupAction.wikipedia:
        return 'wiki|${settings.wikipediaLanguage}|${query.toLowerCase()}';
    }
  }

  Future<LookupResult> execute(
    LookupAction action,
    String rawQuery,
    LookupSettings settings,
  ) async {
    final query = rawQuery.trim();
    if (query.isEmpty) {
      throw const LookupException('No hay texto seleccionado.');
    }
    if (!settings.externalServicesEnabled) {
      throw const LookupException(
        'Los servicios externos están desactivados. Actívalos en Configuración → Ayudas a la lectura.',
        disabled: true,
      );
    }
    final key = _cacheKey(action, query, settings);
    if (settings.cacheEnabled) {
      final cached = _memoryCache[key];
      if (cached != null) return cached.copyWith(fromCache: true);
      await _ensureDiskCache();
      final raw = _diskCache[key];
      if (raw != null) {
        try {
          final decoded = LookupResult.fromJson(
              Map<String, dynamic>.from(jsonDecode(raw) as Map));
          _memoryCache[key] = decoded;
          return decoded.copyWith(fromCache: true);
        } catch (e) { logger.w('Swallowed error in reading_lookup_service.dart: $e'); }
      }
    }

    LookupResult result;
    switch (action) {
      case LookupAction.define:
        result = await _define(query, settings.dictionaryLanguage);
        break;
      case LookupAction.translate:
        result = await _translate(
            query, settings.translationSource, settings.translationTarget);
        break;
      case LookupAction.wikipedia:
        result = await _wikipedia(query, settings.wikipediaLanguage);
        break;
    }

    if (settings.cacheEnabled) {
      _memoryCache[key] = result;
      _diskCache[key] = jsonEncode(result.toJson());
      while (_diskCache.length > lookupMaxCacheEntries) {
        _diskCache.remove(_diskCache.keys.first);
      }
      await _persistDiskCache();
    }
    return result;
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on LookupException {
      rethrow;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 404) {
        throw const LookupException('No se encontraron resultados.');
      }
      if (code == 429) {
        throw const LookupException(
            'El servicio ha limitado las peticiones. Inténtalo de nuevo en unos minutos.');
      }
      if (code != null && code >= 500) {
        throw LookupException(
            'El servicio externo no está disponible ahora (HTTP $code).');
      }
      if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.unknown) {
        throw const LookupException(
          'Sin conexión a Internet. Esta función necesita red; puedes seguir leyendo sin conexión.',
          offline: true,
        );
      }
      if (code != null) {
        throw LookupException('El servicio respondió con HTTP $code.');
      }
      throw const LookupException(
        'Sin conexión a Internet. Esta función necesita red; puedes seguir leyendo sin conexión.',
        offline: true,
      );
    } on SocketException {
      throw const LookupException(
        'Sin conexión a Internet. Esta función necesita red; puedes seguir leyendo sin conexión.',
        offline: true,
      );
    } on TimeoutException {
      throw const LookupException(
        'La consulta tardó demasiado. Comprueba tu conexión e inténtalo de nuevo.',
        offline: true,
      );
    } on FormatException {
      throw const LookupException(
          'La respuesta del servicio externo no tiene el formato esperado.');
    }
  }

  Future<LookupResult> _define(String word, String language) {
    return _guard(() async {
      final url =
          'https://api.dictionaryapi.dev/api/v2/entries/$language/${Uri.encodeComponent(word)}';
      final response = await _dio.get<dynamic>(url);
      final data = response.data;
      if (data is! List || data.isEmpty) {
        throw const LookupException('No se encontró definición para ese texto.');
      }
      final entries = <LookupEntry>[];
      String? phonetic;
      for (final item in data) {
        if (item is! Map) continue;
        final phoneticValue = item['phonetic']?.toString();
        if (phonetic == null && phoneticValue != null && phoneticValue.isNotEmpty) {
          phonetic = phoneticValue;
        }
        final meanings = item['meanings'];
        if (meanings is! List) continue;
        for (final meaning in meanings) {
          if (meaning is! Map) continue;
          final part = meaning['partOfSpeech']?.toString() ?? '';
          final definitions = meaning['definitions'];
          if (definitions is! List) continue;
          for (final definition in definitions) {
            if (definition is! Map) continue;
            final text = definition['definition']?.toString().trim() ?? '';
            if (text.isEmpty) continue;
            entries.add(LookupEntry(
              heading: part.isEmpty ? language : part,
              body: text,
              example: definition['example']?.toString(),
            ));
            if (entries.length >= 8) break;
          }
          if (entries.length >= 8) break;
        }
        if (entries.length >= 8) break;
      }
      if (entries.isEmpty) {
        throw const LookupException('No se encontró definición para ese texto.');
      }
      return LookupResult(
        action: LookupAction.define,
        query: word,
        title: word,
        subtitle: phonetic,
        entries: entries,
      );
    });
  }

  Future<LookupResult> _translate(
      String text, String source, String target) {
    return _guard(() async {
      if (source == target) {
        throw const LookupException(
            'El idioma de origen y el de destino deben ser diferentes.');
      }
      final response = await _dio.get<dynamic>(
        'https://api.mymemory.translated.net/get',
        queryParameters: {
          'q': text,
          'langpair': '$source|$target',
        },
      );
      final data = response.data;
      if (data is! Map) {
        throw const LookupException(
            'La respuesta del servicio de traducción no es válida.');
      }
      final status = data['responseStatus'];
      if (status != null && status.toString() != '200') {
        final message = data['responseDetails']?.toString() ?? '';
        throw LookupException(
          message.isNotEmpty && message != 'PLEASE SELECT TWO DISTINCT LANGUAGES'
              ? 'No se pudo traducir: $message'
              : 'No se pudo traducir el texto seleccionado.',
        );
      }
      final responseData = data['responseData'];
      final translated = responseData is Map
          ? responseData['translatedText']?.toString().trim() ?? ''
          : '';
      if (translated.isEmpty) {
        throw const LookupException('No se pudo traducir el texto seleccionado.');
      }
      final entries = <LookupEntry>[];
      final matches = data['matches'];
      if (matches is List) {
        for (final match in matches.take(3)) {
          if (match is Map) {
            final segment = match['segment']?.toString().trim() ?? '';
            final translation = match['translation']?.toString().trim() ?? '';
            if (segment.isNotEmpty &&
                translation.isNotEmpty &&
                translation != translated) {
              entries.add(LookupEntry(heading: segment, body: translation));
            }
          }
        }
      }
      return LookupResult(
        action: LookupAction.translate,
        query: text,
        title: '$source → $target',
        translation: translated,
        entries: entries,
      );
    });
  }

  Future<LookupResult> _wikipedia(String query, String language) {
    return _guard(() async {
      final searchResponse = await _dio.get<dynamic>(
        'https://$language.wikipedia.org/w/api.php',
        queryParameters: {
          'action': 'query',
          'list': 'search',
          'srsearch': query,
          'srlimit': '1',
          'format': 'json',
          'utf8': '1',
        },
      );
      final searchData = searchResponse.data;
      String? title;
      if (searchData is Map) {
        final queryBlock = searchData['query'];
        if (queryBlock is Map) {
          final search = queryBlock['search'];
          if (search is List && search.isNotEmpty && search.first is Map) {
            title = (search.first as Map)['title']?.toString();
          }
        }
      }
      if (title == null || title.isEmpty) {
        throw const LookupException(
            'No se encontró ningún artículo de Wikipedia para ese texto.');
      }
      final summaryResponse = await _dio.get<dynamic>(
        'https://$language.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent(title)}',
      );
      final summary = summaryResponse.data;
      if (summary is! Map) {
        throw const LookupException('No se pudo leer el artículo de Wikipedia.');
      }
      final extract = summary['extract']?.toString().trim() ?? '';
      if (extract.isEmpty) {
        throw const LookupException(
            'El artículo de Wikipedia no tiene un resumen disponible.');
      }
      Map? contentUrls;
      final rawUrls = summary['content_urls'];
      if (rawUrls is Map && rawUrls['desktop'] is Map) {
        contentUrls = Map<String, dynamic>.from(rawUrls['desktop'] as Map);
      }
      final pageTitle = summary['title']?.toString() ?? title;
      final description = summary['description']?.toString();
      return LookupResult(
        action: LookupAction.wikipedia,
        query: query,
        title: pageTitle,
        subtitle: description,
        extract: extract,
        articleUrl: contentUrls?['page']?.toString(),
        entries: [
          LookupEntry(
            heading: pageTitle,
            body: extract,
          ),
        ],
      );
    });
  }

  void clearMemoryCache() => _memoryCache.clear();

  Future<void> clearAllCache() async {
    _memoryCache.clear();
    _diskCache.clear();
    _diskLoaded = true;
    await _persistDiskCache();
  }
}
