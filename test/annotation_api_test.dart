import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/models/annotation_dto.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _session = AnnotationApiSession(
  serverUrl: 'http://jellyfin.local:8096/',
  accessToken: 'token-123',
  client: 'Jellybris',
  device: 'Test PC',
  deviceId: 'device-1',
  version: '2.2.0',
);

const _bookId = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _userId = '11111111-1111-1111-1111-111111111111';
const _annotationId = '00000000-0000-0000-0000-000000000001';

class _FakeResponse {
  final int statusCode;
  final Object? body;
  final bool throwNetworkError;

  const _FakeResponse(this.statusCode, this.body) : throwNetworkError = false;

  const _FakeResponse.networkError()
      : statusCode = 0,
        body = null,
        throwNetworkError = true;
}

class _RecordedRequest {
  final String method;
  final Uri uri;
  final Map<String, dynamic> headers;
  final Object? body;

  const _RecordedRequest(this.method, this.uri, this.headers, this.body);
}

class _FakeAdapter implements HttpClientAdapter {
  final Queue<_FakeResponse> _responses = Queue<_FakeResponse>();
  final List<_RecordedRequest> requests = [];

  void enqueue(int statusCode, Object? body) {
    _responses.add(_FakeResponse(statusCode, body));
  }

  void enqueueNetworkError() {
    _responses.add(const _FakeResponse.networkError());
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    Object? requestBody;
    if (requestStream != null) {
      final bytes = <int>[];
      await for (final chunk in requestStream) {
        bytes.addAll(chunk);
      }
      if (bytes.isNotEmpty) {
        requestBody = jsonDecode(utf8.decode(bytes));
      }
    }
    requestBody ??= options.data;
    requests.add(_RecordedRequest(
      options.method,
      options.uri,
      Map<String, dynamic>.of(options.headers),
      requestBody,
    ));

    final response = _responses.removeFirst();
    if (response.throwNetworkError) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        message: 'connection refused',
      );
    }
    final body = response.body;
    final text = body == null
        ? ''
        : body is String
            ? body
            : jsonEncode(body);
    return ResponseBody.fromString(
      text,
      response.statusCode,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

AnnotationApi _api(_FakeAdapter adapter, {AnnotationApiSession? session}) {
  final dio = Dio()..httpClientAdapter = adapter;
  return AnnotationApi(session: session ?? _session, dio: dio);
}

Map<String, dynamic> _remoteAnnotationJson({
  String id = _annotationId,
  String note = 'remote note',
  String? deletedAt,
  int revision = 2,
}) {
  return <String, dynamic>{
    'id': id,
    'userId': _userId,
    'itemId': _bookId,
    'kind': 'highlight',
    'format': 'epub',
    'cfiStart': 'epubcfi(/6/4!/4/2/1:0)',
    'cfiEnd': 'epubcfi(/6/4!/4/2/1:10)',
    'page': 3,
    'rects': <double>[0.1, 0.2, 0.8, 0.3],
    'selectedText': 'selected',
    'note': note,
    'color': 4294961979,
    'createdAt': '2026-12-16T10:00:00.0000000Z',
    'updatedAt': '2026-12-16T10:05:00.0000000Z',
    'deletedAt': deletedAt,
    'revision': revision,
  };
}

BookAnnotation _localAnnotation({
  String id = _annotationId,
  String note = 'local note',
  DateTime? deletedAt,
}) {
  return BookAnnotation(
    id: id,
    itemId: _bookId,
    userId: _userId,
    kind: AnnotationKind.note,
    format: 'pdf',
    cfiStart: '',
    cfiEnd: '',
    page: 4,
    rects: const <double>[0.1, 0.2, 0.5, 0.25],
    selectedText: 'texto local',
    note: note,
    color: 0xFFFFEB3B,
    createdAt: DateTime.utc(2026, 12, 16, 9),
    updatedAt: DateTime.utc(2026, 12, 16, 9, 30),
    deletedAt: deletedAt,
    dirty: true,
    serverRevision: 5,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('AnnotationDto maps local model to wire JSON without userId and back',
      () {
    final local = _localAnnotation();
    final dto = AnnotationDto.fromLocal(local);
    final requestJson = dto.toRequestJson();

    expect(requestJson['id'], _annotationId);
    expect(requestJson['itemId'], _bookId);
    expect(requestJson['kind'], 'note');
    expect(requestJson['format'], 'pdf');
    expect(requestJson['page'], 4);
    expect(requestJson['rects'], <double>[0.1, 0.2, 0.5, 0.25]);
    expect(requestJson['color'], 0xFFFFEB3B);
    expect(requestJson['createdAt'], '2026-12-16T09:00:00.000Z');
    expect(requestJson.containsKey('userId'), isFalse);

    final serverDto = AnnotationDto.fromJson(_remoteAnnotationJson());
    final syncedAt = DateTime.utc(2026, 12, 16, 10, 6);
    final mapped = serverDto.toLocal(syncedAt: syncedAt);

    expect(mapped.id, _annotationId);
    expect(mapped.userId, _userId);
    expect(mapped.itemId, _bookId);
    expect(mapped.kind, AnnotationKind.highlight);
    expect(mapped.page, 3);
    expect(mapped.rects, <double>[0.1, 0.2, 0.8, 0.3]);
    expect(mapped.note, 'remote note');
    expect(mapped.color, 0xFFFFEB3B);
    expect(mapped.createdAt, DateTime.utc(2026, 12, 16, 10));
    expect(mapped.updatedAt, DateTime.utc(2026, 12, 16, 10, 5));
    expect(mapped.dirty, isFalse);
    expect(mapped.conflict, isFalse);
    expect(mapped.lastSyncedAt, syncedAt);
    expect(mapped.serverRevision, 2);
  });

  test('annotation kind parsing accepts lowercase and PascalCase responses',
      () {
    expect(annotationKindFromWire('highlight'), AnnotationKind.highlight);
    expect(annotationKindFromWire('Highlight'), AnnotationKind.highlight);
    expect(annotationKindFromWire('NOTE'), AnnotationKind.note);
    expect(annotationKindFromWire(' Bookmark '), AnnotationKind.bookmark);
    final remote = _remoteAnnotationJson()..['kind'] = 'Note';
    expect(AnnotationDto.fromJson(remote).kind, AnnotationKind.note);
    expect(
      () => annotationKindFromWire('unknown'),
      throwsA(isA<FormatException>()),
    );
  });

  test('listAnnotations sends GET with Authorization token and parses DTOs',
      () async {
    final adapter = _FakeAdapter()
      ..enqueue(200, <Map<String, dynamic>>[_remoteAnnotationJson()]);
    final api = _api(adapter);

    final result = await api.listAnnotations(
      itemId: _bookId,
      includeDeleted: true,
    );

    expect(result, hasLength(1));
    expect(result.single.note, 'remote note');
    final request = adapter.requests.single;
    expect(request.method, 'GET');
    expect(request.uri.path, '/Jellybris/Annotations');
    expect(request.uri.queryParameters['itemId'], _bookId);
    expect(request.uri.queryParameters['includeDeleted'], 'true');
    expect(
      request.headers['Authorization'],
      'MediaBrowser Client="Jellybris", Device="Test PC", DeviceId="device-1", Version="2.2.0", Token="token-123"',
    );
  });

  test('upsert/update/delete use POST/PUT/DELETE and map responses', () async {
    final adapter = _FakeAdapter()
      ..enqueue(200, _remoteAnnotationJson(note: 'upserted'))
      ..enqueue(200, _remoteAnnotationJson(note: 'updated', revision: 3))
      ..enqueue(
        200,
        _remoteAnnotationJson(
          note: 'updated',
          deletedAt: '2026-12-16T10:10:00.0000000Z',
          revision: 4,
        ),
      );
    final api = _api(adapter);
    final local = _localAnnotation();

    final upserted = await api.upsertAnnotation(local);
    expect(upserted.note, 'upserted');
    final updated = await api.updateAnnotation(local);
    expect(updated.revision, 3);
    final deleted = await api.deleteAnnotation(_annotationId);
    expect(deleted.deletedAt, DateTime.utc(2026, 12, 16, 10, 10));
    expect(deleted.revision, 4);

    expect(adapter.requests.map((r) => r.method),
        <String>['POST', 'PUT', 'DELETE']);
    expect(adapter.requests[0].uri.path, '/Jellybris/Annotations');
    expect(
        adapter.requests[1].uri.path, '/Jellybris/Annotations/$_annotationId');
    expect(
        adapter.requests[2].uri.path, '/Jellybris/Annotations/$_annotationId');
    final sentBody = adapter.requests[0].body! as Map<String, dynamic>;
    expect(sentBody['kind'], 'note');
    expect(sentBody.containsKey('userId'), isFalse);
  });

  test('syncAnnotations sends batch/since/itemId and parses tombstones',
      () async {
    final adapter = _FakeAdapter()
      ..enqueue(200, <String, dynamic>{
        'serverTime': '2026-12-16T10:06:00.0000000Z',
        'applied': 1,
        'annotations': <Map<String, dynamic>>[
          _remoteAnnotationJson(
            deletedAt: '2026-12-16T10:06:00.0000000Z',
            revision: 6,
          ),
        ],
      });
    final api = _api(adapter);

    final result = await api.syncAnnotations(
      changes: <BookAnnotation>[_localAnnotation()],
      since: DateTime.utc(2026, 12, 16, 10, 0),
      itemId: _bookId,
    );

    expect(result.applied, 1);
    expect(result.serverTime, DateTime.utc(2026, 12, 16, 10, 6));
    expect(
        result.annotations.single.deletedAt, DateTime.utc(2026, 12, 16, 10, 6));
    expect(result.annotations.single.revision, 6);

    final request = adapter.requests.single;
    expect(request.method, 'POST');
    expect(request.uri.path, '/Jellybris/Annotations/Sync');
    final body = request.body! as Map<String, dynamic>;
    expect(body['since'], '2026-12-16T10:00:00.000Z');
    expect(body['itemId'], _bookId);
    expect((body['changes'] as List), hasLength(1));
  });

  test('404 without plugin error body means plugin unavailable', () async {
    final adapter = _FakeAdapter()..enqueue(404, '');
    final api = _api(adapter);

    expect(await api.isPluginAvailable(itemId: _bookId), isFalse);
    final adapter2 = _FakeAdapter()..enqueue(404, '');
    final api2 = _api(adapter2);
    await expectLater(
      api2.listAnnotations(itemId: _bookId),
      throwsA(
        isA<AnnotationApiException>()
            .having(
                (e) => e.kind, 'kind', AnnotationApiErrorKind.pluginUnavailable)
            .having((e) => e.isPluginUnavailable, 'isPluginUnavailable', isTrue)
            .having((e) => e.statusCode, 'statusCode', 404),
      ),
    );
  });

  test('404 with plugin not_found body is annotation not found', () async {
    final adapter = _FakeAdapter()
      ..enqueue(404, <String, dynamic>{
        'code': 'not_found',
        'message': 'Annotation not found.',
      });
    final api = _api(adapter);

    await expectLater(
      api.deleteAnnotation(_annotationId),
      throwsA(
        isA<AnnotationApiException>()
            .having((e) => e.kind, 'kind', AnnotationApiErrorKind.notFound)
            .having(
                (e) => e.isPluginUnavailable, 'isPluginUnavailable', isFalse)
            .having((e) => e.errorCode, 'errorCode', 'not_found')
            .having((e) => e.message, 'message', 'Annotation not found.'),
      ),
    );
  });

  test('maps validation, auth, forbidden, server and network errors', () async {
    final adapter = _FakeAdapter()
      ..enqueue(400, <String, dynamic>{
        'code': 'validation_error',
        'message': 'note must be at most 10000 characters.',
      })
      ..enqueue(401, '')
      ..enqueue(403, '')
      ..enqueue(
          500, <String, dynamic>{'code': 'server_error', 'message': 'boom'})
      ..enqueueNetworkError();
    final api = _api(adapter);

    await expectLater(
      api.upsertAnnotation(_localAnnotation()),
      throwsA(isA<AnnotationApiException>()
          .having((e) => e.kind, 'kind', AnnotationApiErrorKind.validationError)
          .having((e) => e.statusCode, 'statusCode', 400)
          .having((e) => e.errorCode, 'errorCode', 'validation_error')
          .having((e) => e.message, 'message', contains('note'))),
    );
    await expectLater(
      api.listAnnotations(itemId: _bookId),
      throwsA(isA<AnnotationApiException>().having(
          (e) => e.kind, 'kind', AnnotationApiErrorKind.notAuthenticated)),
    );
    await expectLater(
      api.listAnnotations(itemId: _bookId),
      throwsA(isA<AnnotationApiException>()
          .having((e) => e.kind, 'kind', AnnotationApiErrorKind.forbidden)),
    );
    await expectLater(
      api.listAnnotations(itemId: _bookId),
      throwsA(isA<AnnotationApiException>()
          .having((e) => e.kind, 'kind', AnnotationApiErrorKind.serverError)
          .having((e) => e.statusCode, 'statusCode', 500)),
    );
    await expectLater(
      api.listAnnotations(itemId: _bookId),
      throwsA(isA<AnnotationApiException>()
          .having((e) => e.kind, 'kind', AnnotationApiErrorKind.networkError)),
    );
  });

  test('invalid response shape maps to invalidResponse', () async {
    final adapter = _FakeAdapter()
      ..enqueue(200, <String, dynamic>{'not': 'list'});
    final api = _api(adapter);

    await expectLater(
      api.listAnnotations(itemId: _bookId),
      throwsA(isA<AnnotationApiException>().having(
        (e) => e.kind,
        'kind',
        AnnotationApiErrorKind.invalidResponse,
      )),
    );
  });

  test('fromPreferences reads server/token/device from SharedPreferences',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'server': 'http://jellyfin.local:8096',
      'accessToken': 'token-abc',
      'client': 'Jellybris',
      'device': 'Prefs PC',
      'deviceId': 'prefs-device',
      'version': '2.2.0',
    });
    final adapter = _FakeAdapter()
      ..enqueue(200, <Map<String, dynamic>>[_remoteAnnotationJson()]);

    final api = await AnnotationApi.fromPreferences(
      dio: Dio()..httpClientAdapter = adapter,
    );
    await api.listAnnotations(itemId: _bookId);

    expect(
      adapter.requests.single.headers['Authorization'],
      'MediaBrowser Client="Jellybris", Device="Prefs PC", DeviceId="prefs-device", Version="2.2.0", Token="token-abc"',
    );

    SharedPreferences.setMockInitialValues(<String, Object>{});
    await expectLater(
      AnnotationApi.fromPreferences(),
      throwsA(isA<AnnotationApiException>().having(
        (e) => e.kind,
        'kind',
        AnnotationApiErrorKind.notConfigured,
      )),
    );
  });
}
