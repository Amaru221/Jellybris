import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/models/reading_sync_dto.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/reading_sync_api.dart';

const _session = AnnotationApiSession(
  serverUrl: 'http://jellyfin.local:8096/',
  accessToken: 'token-123',
  client: 'Jellybris',
  device: 'Test PC',
  deviceId: 'device-1',
  version: '2.4.0',
);

const _itemId = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _userId = '11111111-1111-1111-1111-111111111111';
const _sessionId = '99999999-9999-9999-9999-999999999999';

class _FakeResponse {
  final int statusCode;
  final Object? body;
  final bool networkError;

  const _FakeResponse(this.statusCode, this.body) : networkError = false;
  const _FakeResponse.networkError()
      : statusCode = 0,
        body = null,
        networkError = true;
}

class _RequestRecord {
  final String method;
  final String path;
  final Object? body;

  const _RequestRecord(this.method, this.path, this.body);
}

class _FakeAdapter implements HttpClientAdapter {
  final Queue<_FakeResponse> _responses = Queue<_FakeResponse>();
  final List<_RequestRecord> requests = [];

  void enqueue(int statusCode, Object? body) =>
      _responses.add(_FakeResponse(statusCode, body));
  void enqueueNetworkError() =>
      _responses.add(const _FakeResponse.networkError());

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    Object? body = options.data;
    if (requestStream != null) {
      final bytes = <int>[];
      await for (final chunk in requestStream) {
        bytes.addAll(chunk);
      }
      if (bytes.isNotEmpty) body = jsonDecode(utf8.decode(bytes));
    }
    requests.add(_RequestRecord(options.method, options.uri.path, body));
    final next = _responses.removeFirst();
    if (next.networkError) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        message: 'connection refused',
      );
    }
    final text = next.body == null
        ? ''
        : next.body is String
            ? next.body as String
            : jsonEncode(next.body);
    final isJson = next.body is Map ||
        next.body is List ||
        (next.body is String &&
            next.body.toString().trimLeft().startsWith('{'));
    return ResponseBody.fromString(
      text,
      next.statusCode,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[
          isJson ? 'application/json' : 'text/plain'
        ],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> _progressJson({
  double percentage = 42.5,
  int revision = 1,
  String? lastReadAt = '2026-12-16T10:00:00.0000000Z',
}) =>
    <String, dynamic>{
      'userId': _userId,
      'itemId': _itemId,
      'percentage': percentage,
      'position': 'epubcfi(/6/4!/4/2/1:5)',
      'isFinished': false,
      'currentPage': 12,
      'totalPages': 40,
      'chapterIndex': 3,
      'chapterTitle': 'Chapter Four',
      'pageInChapter': 2,
      'totalPagesInChapter': 9,
      'deviceId': 'phone-1',
      'lastReadAt': lastReadAt,
      'updatedAt': '2026-12-16T10:05:00.0000000Z',
      'revision': revision,
    };

Map<String, dynamic> _blobJson({int revision = 1}) => <String, dynamic>{
      'userId': _userId,
      'itemId': _itemId,
      'data': <String, dynamic>{
        'theme': 'sepia',
        'marks': <dynamic>[1, 2, 3],
      },
      'deviceId': 'phone-1',
      'updatedAt': '2026-12-16T10:00:00.0000000Z',
      'serverUpdatedAt': '2026-12-16T10:05:00.0000000Z',
      'revision': revision,
    };

Map<String, dynamic> _sessionJson({
  String status = 'active',
  String? endedAt,
  int durationSeconds = 0,
}) =>
    <String, dynamic>{
      'sessionId': _sessionId,
      'userId': _userId,
      'itemId': _itemId,
      'deviceId': 'phone-1',
      'startedAt': '2026-12-16T10:00:00.0000000Z',
      'lastActivityAt': '2026-12-16T10:05:00.0000000Z',
      'endedAt': endedAt,
      'durationSeconds': durationSeconds,
      'status': status,
    };

void main() {
  late _FakeAdapter adapter;
  late ReadingSyncApi api;

  setUp(() {
    adapter = _FakeAdapter();
    api = ReadingSyncApi(
      session: _session,
      dio: Dio()..httpClientAdapter = adapter,
    );
  });

  test('progress GET parses DTO and treats not_found as null', () async {
    adapter.enqueue(200, _progressJson());
    final progress = await api.getProgress(_itemId);
    expect(progress, isNotNull);
    expect(progress!.itemId, _itemId);
    expect(progress.percentage, 42.5);
    expect(progress.chapterTitle, 'Chapter Four');
    expect(progress.lastReadAt, DateTime.utc(2026, 12, 16, 10));
    expect(progress.revision, 1);
    expect(adapter.requests.single.method, 'GET');
    expect(adapter.requests.single.path, '/Jellybris/Progress/$_itemId');

    adapter.enqueue(404, <String, dynamic>{
      'code': 'not_found',
      'message': 'Reading progress not found.',
    });
    expect(await api.getProgress(_itemId), isNull);
  });

  test('progress LIST returns all records for the Continue Reading shelf',
      () async {
    adapter.enqueue(200, <String, dynamic>{
      'items': [
        _progressJson(percentage: 55, revision: 2),
        _progressJson(percentage: 10, revision: 1),
      ],
    });
    final items = await api.getAllProgress();
    expect(items, hasLength(2));
    expect(items.first.percentage, 55);
    expect(items.first.itemId, _itemId);
    expect(adapter.requests.single.method, 'GET');
    expect(adapter.requests.single.path, '/Jellybris/Progress');
  });

  test('GET progress 404 without not_found code means plugin unavailable',
      () async {
    adapter.enqueue(404, 'Not Found');
    await expectLater(
      api.getProgress(_itemId),
      throwsA(isA<AnnotationApiException>().having(
        (e) => e.kind,
        'kind',
        AnnotationApiErrorKind.pluginUnavailable,
      )),
    );
  });

  test('progress PUT returns conflict on 409 with server progress', () async {
    final local = ReadingProgressDto.fromJson(_progressJson());
    adapter.enqueue(200, _progressJson(revision: 2, percentage: 55));
    final saved = await api.putProgress(local);
    expect(saved.conflict, isFalse);
    expect(saved.progress.revision, 2);
    expect(saved.progress.percentage, 55);
    final sent = adapter.requests.single.body as Map<String, dynamic>;
    expect(sent['percentage'], 42.5);
    expect(sent['position'], 'epubcfi(/6/4!/4/2/1:5)');
    expect(sent['lastReadAt'], '2026-12-16T10:00:00.000Z');
    expect(sent.containsKey('userId'), isFalse);

    adapter.enqueue(409, _progressJson(revision: 3, percentage: 80));
    final conflict = await api.putProgress(local);
    expect(conflict.conflict, isTrue);
    expect(conflict.progress.percentage, 80);
    expect(conflict.progress.revision, 3);
  });

  test('progress batch sends changes and parses per-item conflicts', () async {
    final local = ReadingProgressDto.fromJson(_progressJson());
    adapter.enqueue(200, <String, dynamic>{
      'applied': 0,
      'conflicts': 1,
      'results': [
        {
          'itemId': _itemId,
          'conflict': true,
          'progress': _progressJson(revision: 4, percentage: 90),
        }
      ],
    });
    final response = await api.putProgressBatch([local]);
    expect(response.conflicts, 1);
    expect(response.applied, 0);
    expect(response.results.single.conflict, isTrue);
    expect(response.results.single.progress.percentage, 90);
    final sent = adapter.requests.single.body as Map<String, dynamic>;
    expect(sent['changes'], isA<List>());
    expect((sent['changes'] as List).single['itemId'], _itemId);
  });

  test('blob GET/PUT/batch round-trip literal JSON and 409 conflicts',
      () async {
    adapter.enqueue(200, _blobJson());
    final blob = await api.getBlob(_itemId);
    expect(blob, isNotNull);
    expect(blob!.data, isA<Map>());
    expect((blob.data as Map)['theme'], 'sepia');
    expect(adapter.requests.last.path, '/Jellybris/Blobs/$_itemId');

    adapter.enqueue(200, _blobJson(revision: 2));
    final saved = await api.putBlob(blob);
    expect(saved.conflict, isFalse);
    expect(saved.blob.revision, 2);
    final sent = adapter.requests.last.body as Map<String, dynamic>;
    expect(sent['data'], isA<Map>());
    expect(sent['deviceId'], 'phone-1');

    adapter.enqueue(409, _blobJson(revision: 3));
    final conflict = await api.putBlob(blob);
    expect(conflict.conflict, isTrue);
    expect(conflict.blob.revision, 3);

    adapter.enqueue(200, <String, dynamic>{
      'applied': 1,
      'conflicts': 0,
      'results': [
        {'itemId': _itemId, 'conflict': false, 'blob': _blobJson(revision: 4)}
      ],
    });
    final batch = await api.putBlobBatch([blob]);
    expect(batch.applied, 1);
    expect(batch.results.single.blob.revision, 4);
  });

  test('sessions start, heartbeat (active/409 closed) and end', () async {
    adapter.enqueue(200, _sessionJson());
    final started =
        await api.startSession(itemId: _itemId, deviceId: 'phone-1');
    expect(started.sessionId, _sessionId);
    expect(started.isActive, isTrue);
    final startBody = adapter.requests.last.body as Map<String, dynamic>;
    expect(startBody['itemId'], _itemId);
    expect(startBody['deviceId'], 'phone-1');
    expect(adapter.requests.last.path, '/Jellybris/Sessions/start');

    adapter.enqueue(200, _sessionJson());
    final beat = await api.heartbeatSession(_sessionId);
    expect(beat.closed, isFalse);
    expect(beat.session.isActive, isTrue);
    expect(adapter.requests.last.path,
        '/Jellybris/Sessions/$_sessionId/heartbeat');

    adapter.enqueue(
        409,
        _sessionJson(
          status: 'ended',
          endedAt: '2026-12-16T10:05:00.0000000Z',
          durationSeconds: 300,
        ));
    final closedBeat = await api.heartbeatSession(_sessionId);
    expect(closedBeat.closed, isTrue);
    expect(closedBeat.session.status, 'ended');
    expect(closedBeat.session.durationSeconds, 300);

    adapter.enqueue(
        200,
        _sessionJson(
          status: 'ended',
          endedAt: '2026-12-16T10:05:00.0000000Z',
          durationSeconds: 300,
        ));
    final ended = await api.endSession(_sessionId);
    expect(ended.status, 'ended');
    expect(ended.endedAt, DateTime.utc(2026, 12, 16, 10, 5));
    expect(adapter.requests.last.path, '/Jellybris/Sessions/$_sessionId/end');
  });

  test('statistics GET parses totals, streaks, daily breakdown and books',
      () async {
    adapter.enqueue(200, <String, dynamic>{
      'totalReadingSeconds': 1300,
      'totalSessions': 6,
      'booksFinished': 2,
      'activeDays': 4,
      'dailyAverageSeconds': 325,
      'currentStreakDays': 3,
      'longestStreakDays': 5,
      'last30Days': [
        {'date': '2026-12-16', 'readingSeconds': 300, 'sessions': 2}
      ],
      'timePerBook': [
        {'itemId': _itemId, 'readingSeconds': 1020, 'sessions': 3}
      ],
    });
    final stats = await api.getStatistics();
    expect(stats.totalReadingSeconds, 1300);
    expect(stats.totalSessions, 6);
    expect(stats.booksFinished, 2);
    expect(stats.activeDays, 4);
    expect(stats.dailyAverageSeconds, 325);
    expect(stats.currentStreakDays, 3);
    expect(stats.longestStreakDays, 5);
    expect(stats.last30Days.single.date, DateTime.utc(2026, 12, 16));
    expect(stats.last30Days.single.readingSeconds, 300);
    expect(stats.timePerBook.single.itemId, _itemId);
    expect(stats.timePerBook.single.sessions, 3);
    expect(adapter.requests.single.path, '/Jellybris/Statistics');
  });

  test('maps network, 405 and 400 errors like AnnotationApi', () async {
    adapter.enqueueNetworkError();
    await expectLater(
      api.getStatistics(),
      throwsA(isA<AnnotationApiException>().having(
        (e) => e.kind,
        'kind',
        AnnotationApiErrorKind.networkError,
      )),
    );

    adapter.enqueue(405, 'Method Not Allowed');
    await expectLater(
      api.getStatistics(),
      throwsA(isA<AnnotationApiException>().having(
        (e) => e.kind,
        'kind',
        AnnotationApiErrorKind.pluginUnavailable,
      )),
    );

    adapter.enqueue(400, <String, dynamic>{
      'code': 'validation_error',
      'message': 'percentage must be between 0 and 100.'
    });
    await expectLater(
      api.putProgress(ReadingProgressDto(
        itemId: _itemId,
        percentage: 101,
        updatedAt: DateTime.utc(2026),
      )),
      throwsA(isA<AnnotationApiException>().having(
        (e) => e.kind,
        'kind',
        AnnotationApiErrorKind.validationError,
      )),
    );
  });

  test('HTML or malformed 200 responses degrade as plugin unavailable',
      () async {
    adapter.enqueue(200, '<html><body>Jellyfin Web</body></html>');
    await expectLater(
      api.getProgress(_itemId),
      throwsA(isA<AnnotationApiException>()
          .having(
              (e) => e.kind, 'kind', AnnotationApiErrorKind.pluginUnavailable)
          .having((e) => e.message, 'message', contains('0.2.5.0'))),
    );

    adapter.enqueue(200, <String, dynamic>{'itemId': _itemId});
    await expectLater(
      api.getProgress(_itemId),
      throwsA(isA<AnnotationApiException>().having(
        (e) => e.kind,
        'kind',
        AnnotationApiErrorKind.pluginUnavailable,
      )),
    );

    adapter.enqueue(404, <String, dynamic>{
      'code': 'not_found',
      'message': 'Missing route',
    });
    await expectLater(
      api.putProgress(ReadingProgressDto(
        itemId: _itemId,
        percentage: 10,
        updatedAt: DateTime.utc(2026),
      )),
      throwsA(isA<AnnotationApiException>().having(
        (e) => e.kind,
        'kind',
        AnnotationApiErrorKind.pluginUnavailable,
      )),
    );
  });
}
