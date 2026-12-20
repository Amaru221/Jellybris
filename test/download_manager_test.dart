import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/services/download_manager.dart';
import 'package:jellybris/services/download_preparer.dart';
import 'package:path/path.dart' as p;

/// Minimal in-memory HTTP adapter supporting Range/If-Range and failures.
class _FakeAdapter implements HttpClientAdapter {
  final List<Uint8List> payload;
  final List<RequestOptions> requests = [];
  final List<String?> ranges = [];
  final List<String?> ifRanges = [];
  bool supportsRange;
  bool ignoreRange = false;
  int failFirst = 0;
  int failStatus = 503;
  int? truncateTo;
  Duration chunkDelay = Duration.zero;
  int chunkSize = 4;
  int statusOverride = 0;
  final List<String> eventLog = [];

  _FakeAdapter(
    this.payload, {
    this.supportsRange = true,
  });

  int get totalLength => payload.fold<int>(0, (sum, c) => sum + c.length);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    ranges.add(options.headers['Range']?.toString());
    ifRanges.add(options.headers['If-Range']?.toString());
    if (failFirst > 0) {
      failFirst--;
      return ResponseBody.fromString('server error', failStatus, headers: {
        Headers.contentTypeHeader: ['text/plain'],
      });
    }
    if (statusOverride != 0) {
      return ResponseBody.fromString('error', statusOverride, headers: {
        Headers.contentTypeHeader: ['text/plain'],
      });
    }
    var data = _concat(payload);
    final fullLength = data.length;
    if (truncateTo != null && truncateTo! < data.length) {
      // Simulate a server that declares the full length but closes early.
      data = data.sublist(0, truncateTo);
    }
    var status = 200;
    var start = 0;
    final rangeHeader = options.headers['Range']?.toString();
    if (supportsRange && !ignoreRange && rangeHeader != null) {
      final match = RegExp(r'bytes=(\d+)-').firstMatch(rangeHeader);
      if (match != null) {
        start = int.parse(match.group(1)!);
        if (start >= data.length) {
          return ResponseBody.fromString('', 416, headers: {
            'content-range': ['bytes */${data.length}'],
          });
        }
        status = 206;
      }
    }
    final slice = data.sublist(start);
    final headers = <String, List<String>>{
      Headers.contentLengthHeader: [
        '${truncateTo != null && status == 200 ? fullLength : slice.length}'
      ],
      'accept-ranges': [supportsRange ? 'bytes' : 'none'],
      'etag': ['"v1"'],
      'content-disposition': ['attachment; filename="book.pdf"'],
      if (status == 206)
        'content-range': ['bytes $start-${data.length - 1}/${data.length}'],
    };
    eventLog.add('start:${options.uri}');
    final controller = StreamController<Uint8List>();
    Timer? timer;
    var pos = 0;
    void pump() {
      if (controller.isClosed) return;
      if (pos >= slice.length) {
        controller.close();
        return;
      }
      final end = (pos + chunkSize).clamp(0, slice.length);
      controller.add(slice.sublist(pos, end));
      pos = end;
      timer = Timer(chunkDelay, pump);
    }

    cancelFuture?.then((_) {
      timer?.cancel();
      if (!controller.isClosed) controller.close();
    });
    scheduleMicrotask(pump);
    return ResponseBody(controller.stream, status, headers: headers);
  }

  Uint8List _concat(List<Uint8List> chunks) {
    final builder = BytesBuilder();
    for (final chunk in chunks) {
      builder.add(chunk);
    }
    return builder.toBytes();
  }

  @override
  void close({bool force = false}) {}
}

Future<void> _waitFor(
  DownloadManager manager,
  String entryId,
  bool Function(DownloadTask) predicate, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    final task = manager.taskForEntry(entryId);
    if (task != null && predicate(task)) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('Timed out waiting for download state. '
      'Task: ${manager.taskForEntry(entryId)?.state} '
      'error: ${manager.taskForEntry(entryId)?.error}');
}

void main() {
  late Directory tempDir;
  late Directory libraryDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('jellybris_dl_test_');
    libraryDir = Directory(p.join(tempDir.path, 'library'));
    await libraryDir.create(recursive: true);
  });

  tearDown(() async {
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  DownloadManager newManager(
    _FakeAdapter adapter, {
    int maxConcurrency = 2,
    int maxRetries = 2,
    List<Duration>? sleeps,
  }) {
    final dio = Dio();
    dio.httpClientAdapter = adapter;
    final manager = DownloadManager(
      dio: dio,
      libraryDirResolver: () async => libraryDir.path,
      queueFileResolver: () async => p.join(tempDir.path, 'queue.json'),
      sleep: (duration) async {
        sleeps?.add(duration);
      },
      maxConcurrency: maxConcurrency,
      maxRetries: maxRetries,
      retryBaseDelay: const Duration(milliseconds: 50),
    );
    return manager;
  }

  Map<String, String> headers() => {'Authorization': 'test'};

  test('downloads a PDF, verifies integrity and records SHA-256', () async {
    final bytes = Uint8List.fromList(List.generate(128, (i) => i % 251));
    final adapter = _FakeAdapter([bytes]);
    final manager = newManager(adapter);
    await manager.enqueue(
      entryId: 'book-1',
      title: 'My Book',
      url: 'http://server/Items/book-1/Download',
      headers: headers(),
    );
    await _waitFor(
        manager, 'book-1', (t) => t.state == DownloadTaskState.completed);
    final task = manager.taskForEntry('book-1')!;
    expect(task.progress, 1.0);
    expect(task.extension, 'pdf');
    expect(task.totalBytes, bytes.length);
    expect(task.sha256, sha256.convert(bytes).toString());
    final finalFile = File(p.join(task.targetDir, 'book.pdf'));
    expect(await finalFile.exists(), true);
    expect(await finalFile.readAsBytes(), bytes);
    expect(File(task.tempPath).existsSync(), false);
    expect(adapter.requests.first.headers['Range'], isNull);
    manager.dispose();
  });

  test('resumes a partial download using Range and If-Range', () async {
    final bytes = Uint8List.fromList(List.generate(200, (i) => i % 200));
    final adapter = _FakeAdapter([bytes]);
    final manager = newManager(adapter);
    final task = await manager.enqueue(
      entryId: 'book-2',
      title: 'Resume Book',
      url: 'http://server/Items/book-2/Download',
      headers: headers(),
    );
    // Pause first so no task can complete before the partial file is set up.
    await manager.pause(task.id);
    await _waitFor(manager, 'book-2', (t) => t.state == DownloadTaskState.paused);
    // Simulate a partial file left by a previous run.
    final partial = bytes.sublist(0, 80);
    await File(task.tempPath).writeAsBytes(partial);
    task.receivedBytes = partial.length;
    task.totalBytes = bytes.length;
    task.etag = '"v1"';
    task.state = DownloadTaskState.paused;
    await manager.resume(task.id);
    await _waitFor(
        manager, 'book-2', (t) => t.state == DownloadTaskState.completed);
    expect(adapter.ranges.last, 'bytes=${partial.length}-');
    expect(adapter.ifRanges.last, '"v1"');
    final finalFile = File(p.join(task.targetDir, task.fileName));
    expect(await finalFile.readAsBytes(), bytes);
    manager.dispose();
  });

  test('restarts from zero when the server ignores Range', () async {
    final bytes = Uint8List.fromList(List.generate(120, (i) => i + 1));
    final adapter = _FakeAdapter([bytes])
      ..ignoreRange = true
      ..chunkDelay = const Duration(milliseconds: 5)
      ..chunkSize = 8;
    final manager = newManager(adapter);
    final task = await manager.enqueue(
      entryId: 'book-3',
      title: 'No Range Book',
      url: 'http://server/Items/book-3/Download',
      headers: headers(),
    );
    // Pause first so the initial run cannot race with the partial file setup.
    await manager.pause(task.id);
    await _waitFor(manager, 'book-3', (t) => t.state == DownloadTaskState.paused);
    adapter.chunkDelay = Duration.zero;
    await File(task.tempPath).writeAsBytes(bytes.sublist(0, 50));
    task.receivedBytes = 50;
    task.state = DownloadTaskState.paused;
    await manager.resume(task.id);
    await _waitFor(
        manager, 'book-3', (t) => t.state == DownloadTaskState.completed);
    expect(adapter.ranges.last, 'bytes=50-');
    final finalFile = File(p.join(task.targetDir, task.fileName));
    expect(await finalFile.readAsBytes(), bytes);
    manager.dispose();
  });

  test('pause keeps the temporary file and resume completes', () async {
    final bytes = Uint8List.fromList(List.generate(400, (i) => i % 256));
    final adapter = _FakeAdapter([bytes])
      ..chunkDelay = const Duration(milliseconds: 10)
      ..chunkSize = 16;
    final manager = newManager(adapter);
    final task = await manager.enqueue(
      entryId: 'book-4',
      title: 'Pause Book',
      url: 'http://server/Items/book-4/Download',
      headers: headers(),
    );
    await _waitFor(
        manager, 'book-4', (t) => t.receivedBytes >= 32 ||
            t.state == DownloadTaskState.completed);
    await manager.pause(task.id);
    await _waitFor(manager, 'book-4', (t) => t.state == DownloadTaskState.paused);
    expect(File(task.tempPath).existsSync(), true);
    expect(task.receivedBytes, greaterThan(0));
    expect(task.receivedBytes, lessThan(bytes.length));
    final sofar = task.receivedBytes;
    adapter.chunkDelay = Duration.zero;
    await manager.resume(task.id);
    await _waitFor(
        manager, 'book-4', (t) => t.state == DownloadTaskState.completed);
    expect(adapter.ranges.last, 'bytes=$sofar-');
    final finalFile = File(p.join(task.targetDir, task.fileName));
    expect(await finalFile.readAsBytes(), bytes);
    manager.dispose();
  });

  test('cancel deletes temporary files and removes pending work', () async {
    final bytes = Uint8List.fromList(List.generate(300, (i) => i % 256));
    final adapter = _FakeAdapter([bytes])
      ..chunkDelay = const Duration(milliseconds: 10)
      ..chunkSize = 16;
    final manager = newManager(adapter);
    final task = await manager.enqueue(
      entryId: 'book-5',
      title: 'Cancel Book',
      url: 'http://server/Items/book-5/Download',
      headers: headers(),
    );
    await _waitFor(
        manager, 'book-5', (t) => t.receivedBytes >= 16);
    await manager.cancel(task.id);
    await _waitFor(manager, 'book-5', (t) => t.state == DownloadTaskState.cancelled);
    expect(File(task.tempPath).existsSync(), false);
    expect(manager.activeTasks, isEmpty);
    manager.dispose();
  });

  test('retries network errors with exponential backoff', () async {
    final bytes = Uint8List.fromList(List.generate(64, (i) => i));
    final adapter = _FakeAdapter([bytes])..failFirst = 2;
    final sleeps = <Duration>[];
    final manager = newManager(adapter, maxRetries: 3, sleeps: sleeps);
    await manager.enqueue(
      entryId: 'book-6',
      title: 'Retry Book',
      url: 'http://server/Items/book-6/Download',
      headers: headers(),
    );
    await _waitFor(
        manager, 'book-6', (t) => t.state == DownloadTaskState.completed);
    final task = manager.taskForEntry('book-6')!;
    expect(task.attempts, 2);
    expect(adapter.requests.length, 3);
    expect(sleeps.length, 2);
    expect(sleeps[0], const Duration(milliseconds: 50));
    expect(sleeps[1], const Duration(milliseconds: 100));
    manager.dispose();
  });

  test('fails after retries are exhausted and keeps error message', () async {
    final bytes = Uint8List.fromList(List.generate(64, (i) => i));
    final adapter = _FakeAdapter([bytes])..failFirst = 5;
    final manager = newManager(adapter, maxRetries: 1);
    await manager.enqueue(
      entryId: 'book-7',
      title: 'Fail Book',
      url: 'http://server/Items/book-7/Download',
      headers: headers(),
    );
    await _waitFor(manager, 'book-7', (t) => t.state == DownloadTaskState.failed);
    final task = manager.taskForEntry('book-7')!;
    expect(task.attempts, 1);
    expect(task.error, contains('HTTP 503'));
    // Manual resume resets attempts.
    adapter.failFirst = 0;
    await manager.resume(task.id);
    await _waitFor(
        manager, 'book-7', (t) => t.state == DownloadTaskState.completed);
    manager.dispose();
  });

  test('detects truncated downloads (integrity check)', () async {
    final bytes = Uint8List.fromList(List.generate(200, (i) => i));
    final adapter = _FakeAdapter([bytes])..truncateTo = 100;
    final manager = newManager(adapter, maxRetries: 0);
    await manager.enqueue(
      entryId: 'book-8',
      title: 'Broken Book',
      url: 'http://server/Items/book-8/Download',
      headers: headers(),
    );
    await _waitFor(manager, 'book-8', (t) => t.state == DownloadTaskState.failed);
    final task = manager.taskForEntry('book-8')!;
    expect(task.error, contains('Incomplete download'));
    expect(File(task.targetDir).existsSync(), false);
    manager.dispose();
  });

  test('queue respects priority and concurrency limit', () async {
    final order = <String>[];
    final adapter = _FakeAdapter([Uint8List.fromList([1, 2, 3, 4])])
      ..chunkDelay = const Duration(milliseconds: 20)
      ..chunkSize = 1;
    final manager = newManager(adapter, maxConcurrency: 1);
    manager.addListener(() {
      for (final task in manager.tasks) {
        if (task.state == DownloadTaskState.downloading &&
            !order.contains(task.entryId)) {
          order.add(task.entryId);
        }
      }
    });
    await manager.enqueue(
      entryId: 'low',
      title: 'Low',
      url: 'http://server/Items/low/Download',
      headers: headers(),
      priority: 0,
    );
    await manager.enqueue(
      entryId: 'high',
      title: 'High',
      url: 'http://server/Items/high/Download',
      headers: headers(),
      priority: 5,
    );
    await manager.enqueue(
      entryId: 'mid',
      title: 'Mid',
      url: 'http://server/Items/mid/Download',
      headers: headers(),
      priority: 1,
    );
    for (final id in ['low', 'high', 'mid']) {
      await _waitFor(manager, id, (t) => t.state == DownloadTaskState.completed);
    }
    // "low" starts as soon as it is enqueued; once the slot is free, the
    // queued tasks run by priority (high before mid).
    expect(order.length, 3);
    expect(order[0], 'low');
    expect(order[1], 'high');
    expect(order[2], 'mid');
    manager.dispose();
  });

  test('persists and reloads the queue, resuming partial files', () async {
    final bytes = Uint8List.fromList(List.generate(100, (i) => i));
    final adapter = _FakeAdapter([bytes]);
    final tempPath = p.join(libraryDir.path, '.book-9.part');
    await File(tempPath).writeAsBytes(bytes.sublist(0, 40));
    final queued = DownloadTask(
      id: 'book-9',
      entryId: 'book-9',
      title: 'Persisted Book',
      url: 'http://server/Items/book-9/Download',
      headers: headers(),
      libraryDir: libraryDir.path,
      folderName: downloadFolderName('book-9', 'Persisted Book'),
      tempPath: tempPath,
      fileName: 'book.pdf',
      extension: 'pdf',
      targetDir: p.join(libraryDir.path, downloadFolderName('book-9', 'Persisted Book')),
      state: DownloadTaskState.downloading,
      receivedBytes: 40,
      totalBytes: bytes.length,
      etag: '"v1"',
    );
    await File(p.join(tempDir.path, 'queue.json'))
        .writeAsString(jsonEncode([queued.toJson()]));

    final manager2 = newManager(adapter);
    await manager2.init();
    await _waitFor(
        manager2, 'book-9', (t) => t.state == DownloadTaskState.completed);
    expect(adapter.ranges.last, 'bytes=40-');
    final finalFile = File(
        p.join(queued.targetDir, 'book.pdf'));
    expect(await finalFile.readAsBytes(), bytes);
    manager2.dispose();
  });

  test('integrity helpers reject empty/invalid archives', () async {
    final empty = File(p.join(tempDir.path, 'empty.cbz'));
    await empty.writeAsBytes(const []);
    await expectLater(
      verifyDownloadedFile(file: empty, extension: 'cbz'),
      throwsA(isA<DownloadIntegrityException>()),
    );
    final notZip = File(p.join(tempDir.path, 'bad.cbz'));
    await notZip.writeAsBytes(utf8.encode('not a zip file'));
    await expectLater(
      verifyDownloadedFile(file: notZip, extension: 'cbz'),
      throwsA(isA<DownloadIntegrityException>()),
    );
    final notRar = File(p.join(tempDir.path, 'bad.cbr'));
    await notRar.writeAsBytes(utf8.encode('not a rar file'));
    await expectLater(
      verifyDownloadedFile(file: notRar, extension: 'cbr'),
      throwsA(isA<DownloadIntegrityException>()),
    );
    final good = File(p.join(tempDir.path, 'good.pdf'));
    await good.writeAsBytes(List.generate(10, (i) => i));
    await verifyDownloadedFile(file: good, expectedBytes: 10, extension: 'pdf');
    await expectLater(
      verifyDownloadedFile(file: good, expectedBytes: 20, extension: 'pdf'),
      throwsA(isA<DownloadIntegrityException>()),
    );
  });
}

