// Client for the Jellybris Jellyfin plugin annotation API
// (`/Jellybris/Annotations`, Etapa 4 / E4-T6).
//
// Uses Dio with the active Jellyfin session (`server`, `accessToken`, client
// device metadata from SharedPreferences) and exposes typed DTOs plus plugin
// availability detection.

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:jellybris/l10n/service_localizations.dart';
import 'package:jellybris/models/annotation_dto.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/services/session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String annotationApiBasePath = '/Jellybris/Annotations';
const String annotationPluginUnavailableMessage =
    'El plugin Jellybris no está instalado o está desactualizado en este servidor. Instala la versión 0.2.5.0 o superior en Jellyfin y reinicia el servidor.';

String localizedAnnotationPluginUnavailableMessage() =>
    ServiceLocalizations.current?.annotationPluginUnavailableMessage ??
    annotationPluginUnavailableMessage;

enum AnnotationApiErrorKind {
  pluginUnavailable,
  notConfigured,
  notAuthenticated,
  forbidden,
  notFound,
  validationError,
  serverError,
  networkError,
  invalidResponse,
}

class AnnotationApiException implements Exception {
  final String message;
  final AnnotationApiErrorKind kind;
  final int? statusCode;
  final String? errorCode;

  const AnnotationApiException(
    this.message, {
    required this.kind,
    this.statusCode,
    this.errorCode,
  });

  bool get isPluginUnavailable =>
      kind == AnnotationApiErrorKind.pluginUnavailable;

  @override
  String toString() {
    final status = statusCode == null ? '' : ' (HTTP $statusCode)';
    return 'AnnotationApiException[${kind.name}]$status: $message';
  }
}

class AnnotationApiSession {
  final String serverUrl;
  final String accessToken;
  final String client;
  final String device;
  final String deviceId;
  final String version;

  const AnnotationApiSession({
    required this.serverUrl,
    required this.accessToken,
    this.client = 'Jellybris',
    this.device = 'Unknown Device',
    this.deviceId = 'Unknown Device Id',
    this.version = '0.0.0',
  });

  factory AnnotationApiSession.fromPreferences(SharedPreferences prefs) {
    final server = prefs.getString('server')?.trim() ?? '';
    final token = SessionStore.tokenFromPreferences(prefs);
    if (server.isEmpty || token.isEmpty) {
      throw const AnnotationApiException(
        'No active Jellyfin session. Sign in first.',
        kind: AnnotationApiErrorKind.notConfigured,
      );
    }
    return AnnotationApiSession(
      serverUrl: server,
      accessToken: token,
      client: prefs.getString('client') ?? 'Jellybris',
      device: prefs.getString('device') ?? 'Unknown Device',
      deviceId: prefs.getString('deviceId') ?? 'Unknown Device Id',
      version: prefs.getString('version') ?? '0.0.0',
    );
  }

  String get normalizedServerUrl => serverUrl.replaceFirst(RegExp(r'/+$'), '');

  Map<String, String> get headers => <String, String>{
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization':
            'MediaBrowser Client="$client", Device="$device", DeviceId="$deviceId", Version="$version", Token="$accessToken"',
      };
}

class AnnotationApi {
  final AnnotationApiSession session;
  final Dio _dio;
  final Duration requestTimeout;

  AnnotationApi({
    required this.session,
    Dio? dio,
    this.requestTimeout = const Duration(seconds: 15),
  }) : _dio = dio ?? Dio();

  /// Creates a client from the persisted Jellyfin session in SharedPreferences.
  static Future<AnnotationApi> fromPreferences({
    Dio? dio,
    SharedPreferences? prefs,
    Duration requestTimeout = const Duration(seconds: 15),
  }) async {
    final prefsInstance = prefs ?? await SharedPreferences.getInstance();
    return AnnotationApi(
      session: AnnotationApiSession.fromPreferences(prefsInstance),
      dio: dio,
      requestTimeout: requestTimeout,
    );
  }

  /// GET /Jellybris/Annotations?itemId=...
  Future<List<AnnotationDto>> listAnnotations({
    required String itemId,
    bool includeDeleted = false,
    CancelToken? cancelToken,
  }) async {
    final response = await _send(
      () => _dio.get<dynamic>(
        _url(),
        queryParameters: <String, dynamic>{
          'itemId': itemId,
          if (includeDeleted) 'includeDeleted': 'true',
        },
        options: _options(),
        cancelToken: cancelToken,
      ),
    );
    final data = response.data;
    final items = _asList(data);
    return items.map((e) => _parseDto(e)).toList(growable: false);
  }

  /// POST /Jellybris/Annotations (create/upsert).
  Future<AnnotationDto> upsertAnnotation(
    BookAnnotation annotation, {
    CancelToken? cancelToken,
  }) async {
    final response = await _send(
      () => _dio.post<dynamic>(
        _url(),
        data: AnnotationDto.fromLocal(annotation).toRequestJson(),
        options: _options(),
        cancelToken: cancelToken,
      ),
    );
    return _parseDto(response.data);
  }

  /// PUT /Jellybris/Annotations/{id}.
  Future<AnnotationDto> updateAnnotation(
    BookAnnotation annotation, {
    CancelToken? cancelToken,
  }) async {
    final response = await _send(
      () => _dio.put<dynamic>(
        _url('/${Uri.encodeComponent(annotation.id)}'),
        data: AnnotationDto.fromLocal(annotation).toRequestJson(),
        options: _options(),
        cancelToken: cancelToken,
      ),
    );
    return _parseDto(response.data);
  }

  /// DELETE /Jellybris/Annotations/{id} (returns the server tombstone).
  Future<AnnotationDto> deleteAnnotation(
    String id, {
    CancelToken? cancelToken,
  }) async {
    final response = await _send(
      () => _dio.delete<dynamic>(
        _url('/${Uri.encodeComponent(id)}'),
        options: _options(),
        cancelToken: cancelToken,
      ),
    );
    return _parseDto(response.data);
  }

  /// POST /Jellybris/Annotations/Sync (batch push + incremental pull).
  Future<AnnotationSyncResult> syncAnnotations({
    Iterable<BookAnnotation> changes = const [],
    DateTime? since,
    String? itemId,
    CancelToken? cancelToken,
  }) async {
    final payload = <String, dynamic>{
      'changes': [
        for (final change in changes)
          AnnotationDto.fromLocal(change).toRequestJson(),
      ],
      if (since != null) 'since': since.toUtc().toIso8601String(),
      if (itemId != null) 'itemId': itemId,
    };
    final response = await _send(
      () => _dio.post<dynamic>(
        _url('/Sync'),
        data: payload,
        options: _options(),
        cancelToken: cancelToken,
      ),
    );
    try {
      return AnnotationSyncResult.fromJson(_asMap(response.data));
    } on AnnotationApiException {
      rethrow;
    } on Object catch (error) {
      throw AnnotationApiException(
        'Invalid sync response: $error',
        kind: AnnotationApiErrorKind.invalidResponse,
      );
    }
  }

  /// Returns false when the server responds as if the Jellybris plugin route
  /// does not exist (404/405/501 without a plugin `not_found` body).
  /// Other errors (auth, permissions, network, validation) are rethrown.
  Future<bool> isPluginAvailable({
    required String itemId,
    CancelToken? cancelToken,
  }) async {
    try {
      await listAnnotations(itemId: itemId, cancelToken: cancelToken);
      return true;
    } on AnnotationApiException catch (error) {
      if (error.isPluginUnavailable) return false;
      rethrow;
    }
  }

  String _url([String suffix = '']) =>
      '${session.normalizedServerUrl}$annotationApiBasePath$suffix';

  Options _options() => Options(
        headers: session.headers,
        sendTimeout: requestTimeout,
        receiveTimeout: requestTimeout,
      );

  Future<Response<dynamic>> _send(
    Future<Response<dynamic>> Function() send,
  ) async {
    try {
      return await send();
    } on DioException catch (error) {
      throw _mapDioException(error);
    }
  }

  AnnotationDto _parseDto(Object? data) {
    try {
      return AnnotationDto.fromJson(_asMap(data));
    } on AnnotationApiException {
      rethrow;
    } on Object catch (error) {
      throw AnnotationApiException(
        'Invalid annotation response: $error',
        kind: AnnotationApiErrorKind.invalidResponse,
      );
    }
  }

  AnnotationApiException _mapDioException(DioException error) {
    final response = error.response;
    final status = response?.statusCode;
    final body = _tryDecodeMap(response?.data);
    final errorCode = body?['code'] is String ? body!['code'] as String : null;
    final serverMessage =
        body?['message'] is String ? body!['message'] as String : null;

    if (status == 404) {
      if (errorCode == 'not_found') {
        return AnnotationApiException(
          serverMessage ?? 'Annotation not found.',
          kind: AnnotationApiErrorKind.notFound,
          statusCode: status,
          errorCode: errorCode,
        );
      }
      return AnnotationApiException(
        'The Jellybris plugin is not installed or is unavailable on this server.',
        kind: AnnotationApiErrorKind.pluginUnavailable,
        statusCode: status,
        errorCode: errorCode,
      );
    }
    if (status == 405 || status == 501) {
      return AnnotationApiException(
        'The Jellybris plugin is not installed or is unavailable on this server.',
        kind: AnnotationApiErrorKind.pluginUnavailable,
        statusCode: status,
        errorCode: errorCode,
      );
    }
    if (status == 400) {
      return AnnotationApiException(
        serverMessage ?? 'The annotation request is invalid.',
        kind: AnnotationApiErrorKind.validationError,
        statusCode: status,
        errorCode: errorCode ?? 'validation_error',
      );
    }
    if (status == 401) {
      return AnnotationApiException(
        serverMessage ?? 'Jellyfin session is not authenticated.',
        kind: AnnotationApiErrorKind.notAuthenticated,
        statusCode: status,
        errorCode: errorCode,
      );
    }
    if (status == 403) {
      return AnnotationApiException(
        serverMessage ?? 'The user cannot access this library item.',
        kind: AnnotationApiErrorKind.forbidden,
        statusCode: status,
        errorCode: errorCode,
      );
    }
    if (status != null && status >= 500) {
      return AnnotationApiException(
        serverMessage ?? 'Jellyfin server error (HTTP $status).',
        kind: AnnotationApiErrorKind.serverError,
        statusCode: status,
        errorCode: errorCode,
      );
    }

    return AnnotationApiException(
      error.message ?? 'Could not reach the Jellyfin server.',
      kind: AnnotationApiErrorKind.networkError,
      statusCode: status,
      errorCode: errorCode,
    );
  }

  List<dynamic> _asList(Object? data) {
    if (data is List) return data;
    if (data is String && data.isNotEmpty) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is List) return decoded;
      } on FormatException {
        throw AnnotationApiException(
          localizedAnnotationPluginUnavailableMessage(),
          kind: AnnotationApiErrorKind.pluginUnavailable,
        );
      }
    }
    throw const AnnotationApiException(
      'Expected a JSON array of annotations.',
      kind: AnnotationApiErrorKind.invalidResponse,
    );
  }

  Map<String, dynamic> _asMap(Object? data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) {
      return data.map((key, dynamic value) => MapEntry(key.toString(), value));
    }
    if (data is String && data.isNotEmpty) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map<String, dynamic>) return decoded;
        if (decoded is Map) {
          return decoded
              .map((key, dynamic value) => MapEntry(key.toString(), value));
        }
      } on FormatException {
        throw AnnotationApiException(
          localizedAnnotationPluginUnavailableMessage(),
          kind: AnnotationApiErrorKind.pluginUnavailable,
        );
      }
    }
    throw const AnnotationApiException(
      'Expected a JSON object response.',
      kind: AnnotationApiErrorKind.invalidResponse,
    );
  }

  Map<String, dynamic>? _tryDecodeMap(Object? data) {
    try {
      if (data is Map<String, dynamic>) return data;
      if (data is Map) {
        return data
            .map((key, dynamic value) => MapEntry(key.toString(), value));
      }
      if (data is String && data.isNotEmpty) {
        final decoded = jsonDecode(data);
        if (decoded is Map) {
          return decoded.map(
            (key, dynamic value) => MapEntry(key.toString(), value),
          );
        }
      }
    } on Object {
      return null;
    }
    return null;
  }
}
