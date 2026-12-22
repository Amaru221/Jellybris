// Client for the Jellybris Jellyfin plugin reading sync API
// (`/Jellybris/Progress`, `/Jellybris/Blobs`, `/Jellybris/Sessions` and
// `/Jellybris/Statistics`, E6-T6).
//
// Reuses the authenticated Jellyfin session and error kinds from
// `AnnotationApi`, and supports offline-first writes with explicit 409
// conflict results.

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:jellybris/l10n/service_localizations.dart';
import 'package:jellybris/models/favorite_dto.dart';
import 'package:jellybris/models/reading_sync_dto.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String readingProgressBasePath = '/Jellybris/Progress';
const String readingBlobsBasePath = '/Jellybris/Blobs';
const String readingSessionsBasePath = '/Jellybris/Sessions';
const String readingStatisticsBasePath = '/Jellybris/Statistics';
const String favoritesBasePath = '/Jellybris/Favorites';
const String syncStateBasePath = '/Jellybris/SyncState';

const String readingPluginUnavailableMessage =
    'El plugin Jellybris no está actualizado o ha devuelto una respuesta inesperada. Instala la versión 0.2.5.0 o superior en Jellyfin y reinicia el servidor.';

String localizedReadingPluginUnavailableMessage() =>
    ServiceLocalizations.current?.readingPluginUnavailableMessage ??
    readingPluginUnavailableMessage;

class ReadingSyncApi {
  final AnnotationApiSession session;
  final Dio _dio;
  final Duration requestTimeout;

  ReadingSyncApi({
    required this.session,
    Dio? dio,
    this.requestTimeout = const Duration(seconds: 15),
  }) : _dio = dio ?? Dio();

  static Future<ReadingSyncApi> fromPreferences({
    Dio? dio,
    SharedPreferences? prefs,
    Duration requestTimeout = const Duration(seconds: 15),
  }) async {
    final prefsInstance = prefs ?? await SharedPreferences.getInstance();
    return ReadingSyncApi(
      session: AnnotationApiSession.fromPreferences(prefsInstance),
      dio: dio,
      requestTimeout: requestTimeout,
    );
  }

  /// GET /Jellybris/SyncState. Returns the per-user data epoch used to detect
  /// administrator wipes. Older plugins answer 404/plugin unavailable.
  Future<SyncStateDto> getSyncState({CancelToken? cancelToken}) async {
    final response = await _send(
      () => _dio.get<dynamic>(
        _url(syncStateBasePath),
        options: _options(),
        cancelToken: cancelToken,
      ),
      notFoundIsPluginUnavailable: true,
    );
    return _parseResponse(
      () => SyncStateDto.fromJson(_asMap(response.data)),
    );
  }

  /// GET /Jellybris/Progress. Returns every stored progress record for the
  /// authenticated user so the "Continue reading" shelf can be synchronized.
  Future<List<ReadingProgressDto>> getAllProgress({
    CancelToken? cancelToken,
  }) async {
    final response = await _send(
      () => _dio.get<dynamic>(
        _url(readingProgressBasePath),
        options: _options(),
        cancelToken: cancelToken,
      ),
      notFoundIsPluginUnavailable: true,
    );
    return _parseResponse(
      () => ReadingProgressListResponse.fromJson(_asMap(response.data)).items,
    );
  }

  /// GET /Jellybris/Progress/{itemId}. Returns null when the server answers
  /// 404 with `code=not_found` (no progress saved yet for this user/item).
  Future<ReadingProgressDto?> getProgress(
    String itemId, {
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _send(
        () => _dio.get<dynamic>(
          _url(readingProgressBasePath, '/${Uri.encodeComponent(itemId)}'),
          options: _options(),
          cancelToken: cancelToken,
        ),
      );
      final parsed = _parseResponse(
        () => ReadingProgressDto.fromJson(_asMap(response.data)),
      );
      return parsed;
    } on AnnotationApiException catch (error) {
      if (error.kind == AnnotationApiErrorKind.notFound) return null;
      rethrow;
    }
  }

  /// PUT /Jellybris/Progress/{itemId}. Returns `conflict=true` with the
  /// current server progress when the server responds 409 Conflict.
  Future<ReadingProgressWriteResult> putProgress(
    ReadingProgressDto progress, {
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.put<dynamic>(
        _url(
          readingProgressBasePath,
          '/${Uri.encodeComponent(progress.itemId)}',
        ),
        data: progress.toRequestJson(),
        options: _options(),
        cancelToken: cancelToken,
      );
      return ReadingProgressWriteResult(
        progress: _parseResponse(
          () => ReadingProgressDto.fromJson(_asMap(response.data)),
        ),
        conflict: false,
      );
    } on DioException catch (error) {
      if (error.response?.statusCode == 409) {
        return ReadingProgressWriteResult(
          progress: _parseResponse(
            () => ReadingProgressDto.fromJson(_asMap(error.response?.data)),
          ),
          conflict: true,
        );
      }
      throw _mapWriteDioException(error);
    }
  }

  /// PUT /Jellybris/Progress/batch.
  Future<ReadingProgressBatchResponse> putProgressBatch(
    List<ReadingProgressDto> changes, {
    CancelToken? cancelToken,
  }) async {
    final response = await _send(
      () => _dio.put<dynamic>(
        _url(readingProgressBasePath, '/batch'),
        data: <String, dynamic>{
          'changes': [
            for (final change in changes) change.toBatchEntryJson(),
          ],
        },
        options: _options(),
        cancelToken: cancelToken,
      ),
      notFoundIsPluginUnavailable: true,
    );
    return _parseResponse(
      () => ReadingProgressBatchResponse.fromJson(_asMap(response.data)),
    );
  }

  /// GET /Jellybris/Blobs/{itemId}. Returns null when no blob exists yet.
  Future<ClientDataBlobDto?> getBlob(
    String itemId, {
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _send(
        () => _dio.get<dynamic>(
          _url(readingBlobsBasePath, '/${Uri.encodeComponent(itemId)}'),
          options: _options(),
          cancelToken: cancelToken,
        ),
      );
      final parsed = _parseResponse(
        () => ClientDataBlobDto.fromJson(_asMap(response.data)),
      );
      return parsed;
    } on AnnotationApiException catch (error) {
      if (error.kind == AnnotationApiErrorKind.notFound) return null;
      rethrow;
    }
  }

  /// PUT /Jellybris/Blobs/{itemId}; 409 returns the current server blob.
  Future<ClientDataBlobWriteResult> putBlob(
    ClientDataBlobDto blob, {
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.put<dynamic>(
        _url(readingBlobsBasePath, '/${Uri.encodeComponent(blob.itemId)}'),
        data: blob.toRequestJson(),
        options: _options(),
        cancelToken: cancelToken,
      );
      return ClientDataBlobWriteResult(
        blob: _parseResponse(
          () => ClientDataBlobDto.fromJson(_asMap(response.data)),
        ),
        conflict: false,
      );
    } on DioException catch (error) {
      if (error.response?.statusCode == 409) {
        return ClientDataBlobWriteResult(
          blob: _parseResponse(
            () => ClientDataBlobDto.fromJson(_asMap(error.response?.data)),
          ),
          conflict: true,
        );
      }
      throw _mapWriteDioException(error);
    }
  }

  /// PUT /Jellybris/Blobs/batch.
  Future<ClientDataBlobBatchResponse> putBlobBatch(
    List<ClientDataBlobDto> changes, {
    CancelToken? cancelToken,
  }) async {
    final response = await _send(
      () => _dio.put<dynamic>(
        _url(readingBlobsBasePath, '/batch'),
        data: <String, dynamic>{
          'changes': [
            for (final change in changes) change.toBatchEntryJson(),
          ],
        },
        options: _options(),
        cancelToken: cancelToken,
      ),
      notFoundIsPluginUnavailable: true,
    );
    return _parseResponse(
      () => ClientDataBlobBatchResponse.fromJson(_asMap(response.data)),
    );
  }

  /// POST /Jellybris/Sessions/start.
  Future<ReadingSessionDto> startSession({
    required String itemId,
    String? deviceId,
    CancelToken? cancelToken,
  }) async {
    final response = await _send(
      () => _dio.post<dynamic>(
        _url(readingSessionsBasePath, '/start'),
        data: <String, dynamic>{
          'itemId': itemId,
          if (deviceId != null && deviceId.isNotEmpty) 'deviceId': deviceId,
        },
        options: _options(),
        cancelToken: cancelToken,
      ),
      notFoundIsPluginUnavailable: true,
    );
    return _parseResponse(
      () => ReadingSessionDto.fromJson(_asMap(response.data)),
    );
  }

  /// POST /Jellybris/Sessions/{sessionId}/heartbeat. A 409 means the session
  /// was already closed; the current session is returned with `closed=true`.
  Future<ReadingSessionHeartbeatResult> heartbeatSession(
    String sessionId, {
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        _url(
          readingSessionsBasePath,
          '/${Uri.encodeComponent(sessionId)}/heartbeat',
        ),
        data: const <String, dynamic>{},
        options: _options(),
        cancelToken: cancelToken,
      );
      return ReadingSessionHeartbeatResult(
        session: _parseResponse(
          () => ReadingSessionDto.fromJson(_asMap(response.data)),
        ),
        closed: false,
      );
    } on DioException catch (error) {
      if (error.response?.statusCode == 409) {
        return ReadingSessionHeartbeatResult(
          session: _parseResponse(
            () => ReadingSessionDto.fromJson(_asMap(error.response?.data)),
          ),
          closed: true,
        );
      }
      throw _mapWriteDioException(error);
    }
  }

  /// POST /Jellybris/Sessions/{sessionId}/end.
  Future<ReadingSessionDto> endSession(
    String sessionId, {
    CancelToken? cancelToken,
  }) async {
    final response = await _send(
      () => _dio.post<dynamic>(
        _url(
          readingSessionsBasePath,
          '/${Uri.encodeComponent(sessionId)}/end',
        ),
        data: const <String, dynamic>{},
        options: _options(),
        cancelToken: cancelToken,
      ),
      notFoundIsPluginUnavailable: true,
    );
    return _parseResponse(
      () => ReadingSessionDto.fromJson(_asMap(response.data)),
    );
  }

  /// GET /Jellybris/Statistics.
  Future<ReadingStatisticsDto> getStatistics({CancelToken? cancelToken}) async {
    final response = await _send(
      () => _dio.get<dynamic>(
        _url(readingStatisticsBasePath),
        options: _options(),
        cancelToken: cancelToken,
      ),
      notFoundIsPluginUnavailable: true,
    );
    return _parseResponse(
      () => ReadingStatisticsDto.fromJson(_asMap(response.data)),
    );
  }

  /// GET /Jellybris/Favorites. Returns every record for the user, including
  /// unfavorited tombstones.
  Future<List<FavoriteDto>> getFavorites({CancelToken? cancelToken}) async {
    final response = await _send(
      () => _dio.get<dynamic>(
        _url(favoritesBasePath),
        options: _options(),
        cancelToken: cancelToken,
      ),
      notFoundIsPluginUnavailable: true,
    );
    return _parseResponse(
      () => FavoriteListResponse.fromJson(_asMap(response.data)).items,
    );
  }

  /// GET /Jellybris/Favorites/{itemId}; null when no record exists yet.
  Future<FavoriteDto?> getFavorite(
    String itemId, {
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _send(
        () => _dio.get<dynamic>(
          _url(favoritesBasePath, '/${Uri.encodeComponent(itemId)}'),
          options: _options(),
          cancelToken: cancelToken,
        ),
      );
      final parsed = _parseResponse(
        () => FavoriteDto.fromJson(_asMap(response.data)),
      );
      return parsed;
    } on AnnotationApiException catch (error) {
      if (error.kind == AnnotationApiErrorKind.notFound) return null;
      rethrow;
    }
  }

  /// PUT /Jellybris/Favorites/{itemId}; 409 returns the current server state.
  Future<FavoriteWriteResult> putFavorite(
    FavoriteDto favorite, {
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.put<dynamic>(
        _url(
          favoritesBasePath,
          '/${Uri.encodeComponent(favorite.itemId)}',
        ),
        data: favorite.toRequestJson(),
        options: _options(),
        cancelToken: cancelToken,
      );
      return FavoriteWriteResult(
        favorite: _parseResponse(
          () => FavoriteDto.fromJson(_asMap(response.data)),
        ),
        conflict: false,
      );
    } on DioException catch (error) {
      if (error.response?.statusCode == 409) {
        return FavoriteWriteResult(
          favorite: _parseResponse(
            () => FavoriteDto.fromJson(_asMap(error.response?.data)),
          ),
          conflict: true,
        );
      }
      throw _mapWriteDioException(error);
    }
  }

  /// PUT /Jellybris/Favorites/batch.
  Future<FavoriteBatchResponse> putFavoriteBatch(
    List<FavoriteDto> changes, {
    CancelToken? cancelToken,
  }) async {
    final response = await _send(
      () => _dio.put<dynamic>(
        _url(favoritesBasePath, '/batch'),
        data: <String, dynamic>{
          'changes': [for (final change in changes) change.toBatchEntryJson()],
        },
        options: _options(),
        cancelToken: cancelToken,
      ),
      notFoundIsPluginUnavailable: true,
    );
    return _parseResponse(
      () => FavoriteBatchResponse.fromJson(_asMap(response.data)),
    );
  }

  String _url(String basePath, [String suffix = '']) =>
      '${session.normalizedServerUrl}$basePath$suffix';

  Options _options() => Options(
        headers: session.headers,
        sendTimeout: requestTimeout,
        receiveTimeout: requestTimeout,
      );

  Future<Response<dynamic>> _send(
    Future<Response<dynamic>> Function() send, {
    bool notFoundIsPluginUnavailable = false,
  }) async {
    try {
      return await send();
    } on DioException catch (error) {
      final mapped = _mapDioException(error);
      if (notFoundIsPluginUnavailable &&
          mapped.kind == AnnotationApiErrorKind.notFound) {
        throw _mapWriteNotFoundException(mapped);
      }
      throw mapped;
    }
  }

  AnnotationApiException _mapWriteDioException(DioException error) {
    final mapped = _mapDioException(error);
    if (mapped.kind == AnnotationApiErrorKind.notFound) {
      return _mapWriteNotFoundException(mapped);
    }
    return mapped;
  }

  AnnotationApiException _mapWriteNotFoundException(
          AnnotationApiException mapped) =>
      AnnotationApiException(
        localizedReadingPluginUnavailableMessage(),

        kind: AnnotationApiErrorKind.pluginUnavailable,
        statusCode: mapped.statusCode,
        errorCode: mapped.errorCode,
      );

  T _parseResponse<T>(T Function() parser) {
    try {
      return parser();
    } on AnnotationApiException catch (error) {
      if (error.kind == AnnotationApiErrorKind.invalidResponse) {
        throw AnnotationApiException(
          localizedReadingPluginUnavailableMessage(),
          kind: AnnotationApiErrorKind.pluginUnavailable,
        );
      }
      rethrow;
    } on Object {
      throw AnnotationApiException(
        localizedReadingPluginUnavailableMessage(),
        kind: AnnotationApiErrorKind.pluginUnavailable,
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
          serverMessage ?? 'Resource not found.',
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
        serverMessage ?? 'The reading sync request is invalid.',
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

  Map<String, dynamic> _asMap(Object? data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) {
      return data.map((key, dynamic value) => MapEntry(key.toString(), value));
    }
    if (data is String && data.isNotEmpty) {
      final decoded = jsonDecode(data);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) {
        return decoded
            .map((key, dynamic value) => MapEntry(key.toString(), value));
      }
    }
    throw const AnnotationApiException(
      'Expected a JSON object response.',
      kind: AnnotationApiErrorKind.invalidResponse,
    );
  }

  Map<String, dynamic>? _tryDecodeMap(Object? data) {
    try {
      return _asMap(data);
    } on Object {
      return null;
    }
  }
}