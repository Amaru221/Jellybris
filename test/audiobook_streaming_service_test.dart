import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/services/audiobook_streaming_service.dart';
import 'package:path/path.dart' as p;

Entry _entry(String id) => Entry(
      id: id,
      title: 'Audio de prueba',
      description: '',
      imagePath: '',
      releaseDate: '',
      path: 'audio/libro.m4b',
      url: 'http://127.0.0.1',
      tags: const [],
      rating: 0,
      type: EntryType.audiobook,
    );

class _LocalResponse {
  final int statusCode;
  final Uint8List bytes;
  final HttpHeaders headers;

  const _LocalResponse(this.statusCode, this.bytes, this.headers);
}

Future<_LocalResponse> _getLocal(Uri uri, {String? range}) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(uri);
    if (range != null) request.headers.set(HttpHeaders.rangeHeader, range);
    final response = await request.close();
    final builder = BytesBuilder(copy: false);
    await for (final chunk in response) {
      builder.add(chunk);
    }
    return _LocalResponse(
      response.statusCode,
      builder.takeBytes(),
      response.headers,
    );
  } finally {
    client.close(force: true);
  }
}

Future<HttpServer> _startUpstream({
  required Uint8List payload,
  required bool supportsRange,
  required List<String?> recordedRanges,
}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    final rangeHeader = request.headers.value(HttpHeaders.rangeHeader);
    recordedRanges.add(rangeHeader);
    final response = request.response;
    response.headers.set(HttpHeaders.contentTypeHeader, 'audio/mp4');
    response.headers.set(HttpHeaders.etagHeader, '"payload-v1"');
    if (!supportsRange) {
      response.statusCode = HttpStatus.ok;
      response.headers.contentLength = payload.length;
      response.add(payload);
      await response.close();
      return;
    }
    final match = RegExp(r'^bytes=(\d+)-(\d+)$').firstMatch(rangeHeader ?? '');
    if (match == null) {
      response.statusCode = HttpStatus.ok;
      response.headers.contentLength = payload.length;
      response.add(payload);
      await response.close();
      return;
    }
    final start = int.parse(match.group(1)!);
    final end = int.parse(match.group(2)!);
    final slice = payload.sublist(start, end + 1);
    response.statusCode = HttpStatus.partialContent;
    response.headers.set(
      HttpHeaders.contentRangeHeader,
      'bytes $start-$end/${payload.length}',
    );
    response.headers.contentLength = slice.length;
    response.add(slice);
    await response.close();
  });
  return server;
}

void main() {
  late Directory tempDir;
  late HttpServer upstream;
  late Uint8List payload;
  late List<String?> requestedRanges;
  late AudiobookStreamingService service;
  final entry = _entry('audio-1');

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('jb_stream_cache_');
    payload = Uint8List.fromList(List<int>.generate(40, (i) => i + 1));
    requestedRanges = <String?>[];
  });

  tearDown(() async {
    try {
      await upstream.close(force: true);
    } catch (_) {}
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('range streaming fetches and caches only the requested chunks', () async {
    upstream = await _startUpstream(
      payload: payload,
      supportsRange: true,
      recordedRanges: requestedRanges,
    );
    service = AudiobookStreamingService(
      chunkSize: 8,
      connectionProvider: (entry) async => AudiobookStreamConnection(
        url: Uri.parse(
          'http://127.0.0.1:${upstream.port}/Items/${entry.id}/Download',
        ),
        headers: const {'X-Test': '1'},
      ),
      directoryProvider: (entry) async =>
          Directory(p.join(tempDir.path, entry.id)),
    );

    final session = await service.openSession(entry);
    expect(session.supportsRange, isTrue);
    expect(session.totalBytes, payload.length);
    expect(session.contentType, 'audio/mp4');
    expect(requestedRanges, ['bytes=0-0']);

    // Range 10..15 lives inside chunk 1 (bytes 8..15).
    final first = await _getLocal(session.localUri, range: 'bytes=10-15');
    expect(first.statusCode, HttpStatus.partialContent);
    expect(first.bytes, payload.sublist(10, 16));
    expect(first.headers.value(HttpHeaders.contentRangeHeader),
        'bytes 10-15/${payload.length}');
    expect(first.headers.value(HttpHeaders.acceptRangesHeader), 'bytes');
    expect(requestedRanges, ['bytes=0-0', 'bytes=8-15']);

    // Re-reading the same bytes is served from the disk cache.
    final cached = await _getLocal(session.localUri, range: 'bytes=10-15');
    expect(cached.bytes, payload.sublist(10, 16));
    expect(requestedRanges, ['bytes=0-0', 'bytes=8-15']);

    // A range spanning chunks 3 and 4 loads only those missing chunks.
    final spanning = await _getLocal(session.localUri, range: 'bytes=25-39');
    expect(spanning.statusCode, HttpStatus.partialContent);
    expect(spanning.bytes, payload.sublist(25, 40));
    expect(requestedRanges, [
      'bytes=0-0',
      'bytes=8-15',
      'bytes=24-31',
      'bytes=32-39',
    ]);

    final full = await _getLocal(session.localUri);
    expect(full.statusCode, HttpStatus.ok);
    expect(full.bytes, payload);
    await session.dispose();

    // A new session reuses the cached chunks and only probes the server.
    final reopenRequests = <String?>[];
    final secondUpstream = await _startUpstream(
      payload: payload,
      supportsRange: true,
      recordedRanges: reopenRequests,
    );
    addTearDown(() => secondUpstream.close(force: true));
    final reopenedService = AudiobookStreamingService(
      chunkSize: 8,
      connectionProvider: (entry) async => AudiobookStreamConnection(
        url: Uri.parse(
          'http://127.0.0.1:${secondUpstream.port}/Items/${entry.id}/Download',
        ),
        headers: const {},
      ),
      directoryProvider: (entry) async =>
          Directory(p.join(tempDir.path, entry.id)),
    );
    final reopened = await reopenedService.openSession(entry);
    final cachedAfterReopen =
        await _getLocal(reopened.localUri, range: 'bytes=10-15');
    expect(cachedAfterReopen.bytes, payload.sublist(10, 16));
    expect(reopenRequests, ['bytes=0-0']);
    await reopened.dispose();
  });

  test('falls back to progressive caching when the server ignores Range',
      () async {
    upstream = await _startUpstream(
      payload: payload,
      supportsRange: false,
      recordedRanges: requestedRanges,
    );
    service = AudiobookStreamingService(
      chunkSize: 8,
      connectionProvider: (entry) async => AudiobookStreamConnection(
        url: Uri.parse(
          'http://127.0.0.1:${upstream.port}/Items/${entry.id}/Download',
        ),
        headers: const {},
      ),
      directoryProvider: (entry) async =>
          Directory(p.join(tempDir.path, entry.id)),
    );

    final session = await service.openSession(entry);
    expect(session.supportsRange, isFalse);
    expect(session.totalBytes, payload.length);

    final response = await _getLocal(session.localUri, range: 'bytes=5-12');
    expect(response.statusCode, HttpStatus.partialContent);
    expect(response.bytes, payload.sublist(5, 13));
    expect(response.headers.value(HttpHeaders.contentRangeHeader),
        'bytes 5-12/${payload.length}');

    // The background sequential download populated the cache; reading another
    // chunk does not require another network request.
    final second = await _getLocal(session.localUri, range: 'bytes=0-3');
    expect(second.bytes, payload.sublist(0, 4));
    expect(requestedRanges.length, 2);
    await session.dispose();
  });

  test('invalid range returns 416 and auth errors are reported', () async {
    upstream = await _startUpstream(
      payload: payload,
      supportsRange: true,
      recordedRanges: requestedRanges,
    );
    service = AudiobookStreamingService(
      chunkSize: 8,
      connectionProvider: (entry) async => AudiobookStreamConnection(
        url: Uri.parse(
          'http://127.0.0.1:${upstream.port}/Items/${entry.id}/Download',
        ),
        headers: const {},
      ),
      directoryProvider: (entry) async =>
          Directory(p.join(tempDir.path, entry.id)),
    );
    final session = await service.openSession(entry);
    final invalid = await _getLocal(session.localUri, range: 'bytes=100-120');
    expect(invalid.statusCode, HttpStatus.requestedRangeNotSatisfiable);
    expect(invalid.headers.value(HttpHeaders.contentRangeHeader),
        'bytes */${payload.length}');
    await session.dispose();

    final unauthorized = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    unauthorized.listen((request) async {
      request.response.statusCode = HttpStatus.unauthorized;
      await request.response.close();
    });
    addTearDown(() => unauthorized.close(force: true));
    final failing = AudiobookStreamingService(
      connectionProvider: (entry) async => AudiobookStreamConnection(
        url: Uri.parse(
          'http://127.0.0.1:${unauthorized.port}/Items/${entry.id}/Download',
        ),
        headers: const {},
      ),
      directoryProvider: (entry) async =>
          Directory(p.join(tempDir.path, 'failing-${entry.id}')),
    );
    await expectLater(
      failing.openSession(_entry('audio-2')),
      throwsA(isA<AudiobookStreamException>()),
    );
  });
}
