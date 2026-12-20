import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/services/download_manager.dart';
import 'package:path/path.dart' as p;

class _TestAdapter implements HttpClientAdapter {
  final Uint8List payload;
  int failFirst;
  int failStatus;
  Duration chunkDelay;
  int chunkSize;
  final List<RequestOptions> requests = [];

  _TestAdapter(
    this.payload, {
    this.failFirst = 0,
    this.failStatus = 500,
    this.chunkDelay = Duration.zero,
    this.chunkSize = 16,
  });

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (failFirst > 0) {
      failFirst--;
      return ResponseBody.fromString('server error', failStatus, headers: {
        Headers.contentTypeHeader: ['text/plain'],
      });
    }
    final controller = StreamController<Uint8List>();
    Timer? timer;
    var pos = 0;
    void pump() {
      if (controller.isClosed) return;
      if (pos >= payload.length) {
        controller.close();
        return;
      }
      final end = (pos + chunkSize).clamp(0, payload.length);
      controller.add(payload.sublist(pos, end));
      pos = end;
      if (chunkDelay > Duration.zero) {
        timer = Timer(chunkDelay, pump);
      } else {
        scheduleMicrotask(pump);
      }
    }

    cancelFuture?.whenComplete(() {
      timer?.cancel();
      if (!controller.isClosed) controller.close();
    });
    scheduleMicrotask(pump);
    return ResponseBody(
      controller.stream,
      200,
      headers: {
        Headers.contentLengthHeader: ['${payload.length}'],
        'accept-ranges': ['bytes'],
        'content-disposition': ['attachment; filename="book.pdf"'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<void> _waitFor(
  DownloadManager manager,
  String entryId,
  bool Function(DownloadTask task) predicate,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 10));
  while (DateTime.now().isBefore(deadline)) {
    final task = manager.taskForEntry(entryId);
    if (task != null && predicate(task)) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  final task = manager.taskForEntry(entryId);
  fail('Timed out waiting for download state. Task: ${task?.state} '
      'error: ${task?.error}');
}

Future<void> _waitUntil(bool Function() predicate) async {
  final deadline = DateTime.now().add(const Duration(seconds: 10));
  while (DateTime.now().isBefore(deadline)) {
    if (predicate()) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('Timed out waiting for filesystem cleanup');
}

void main() {
  late Directory tempDir;
  late Directory libraryDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('jb_dl_state_test');
    libraryDir = Directory(p.join(tempDir.path, 'library'));
    await libraryDir.create(recursive: true);
  });

  tearDown(() async {
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  DownloadManager newManager(
    _TestAdapter adapter, {
    ProfileDatabaseRunner? runner,
    int maxRetries = 0,
  }) {
    final dio = Dio()..httpClientAdapter = adapter;
    return DownloadManager(
      dio: dio,
      libraryDirResolver: () async => libraryDir.path,
      queueFileResolver: () async => p.join(tempDir.path, 'queue.json'),
      sleep: (_) async {},
      maxRetries: maxRetries,
      profileDatabaseRunner: runner ?? (_, __) async {},
    );
  }

  test('paused state survives a restart and is not auto-resumed', () async {
    final bytes = Uint8List.fromList(List<int>.generate(400, (i) => i % 256));
    final adapter = _TestAdapter(
      bytes,
      chunkDelay: const Duration(milliseconds: 10),
      chunkSize: 16,
    );
    final manager = newManager(adapter);
    final task = await manager.enqueue(
      entryId: 'book-pause',
      title: 'Pause Book',
      url: 'http://server/Items/book-pause/Download',
      headers: const {},
    );
    await _waitFor(manager, 'book-pause',
        (t) => t.receivedBytes >= 32 || t.state == DownloadTaskState.completed);
    await manager.pause(task.id);
    await _waitFor(manager, 'book-pause', (t) => t.state == DownloadTaskState.paused);
    final partial = File(task.tempPath);
    expect(partial.existsSync(), isTrue);
    final partialSize = partial.lengthSync();
    manager.dispose();

    // Simulate restart with a new manager reading the same queue file.
    final adapter2 = _TestAdapter(bytes);
    final manager2 = newManager(adapter2);
    await manager2.init();
    final restored = manager2.taskForEntry('book-pause');
    expect(restored, isNotNull);
    expect(restored!.state, DownloadTaskState.paused);
    expect(restored.receivedBytes, partialSize);
    expect(adapter2.requests, isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(manager2.taskForEntry('book-pause')!.state,
        DownloadTaskState.paused);
    expect(adapter2.requests, isEmpty);

    // Manual resume completes the download.
    await manager2.resume(restored.id);
    await _waitFor(manager2, 'book-pause',
        (t) => t.state == DownloadTaskState.completed);
    final finalFile = File(p.join(restored.targetDir, 'book.pdf'));
    expect(finalFile.existsSync(), isTrue);
    expect(finalFile.readAsBytesSync(), bytes);
    manager2.dispose();
  });

  test('failed state and error survive a restart for manual retry', () async {
    final bytes = Uint8List.fromList(List<int>.generate(128, (i) => i % 251));
    final adapter = _TestAdapter(bytes, failFirst: 1);
    final manager = newManager(adapter);
    final task = await manager.enqueue(
      entryId: 'book-fail',
      title: 'Fail Book',
      url: 'http://server/Items/book-fail/Download',
      headers: const {},
    );
    await _waitFor(
        manager, 'book-fail', (t) => t.state == DownloadTaskState.failed);
    expect(task.error, isNotNull);
    expect(adapter.requests, hasLength(1));
    final savedError = task.error;
    manager.dispose();

    final adapter2 = _TestAdapter(bytes);
    final manager2 = newManager(adapter2);
    await manager2.init();
    final restored = manager2.taskForEntry('book-fail');
    expect(restored, isNotNull);
    expect(restored!.state, DownloadTaskState.failed);
    expect(restored.error, savedError);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(adapter2.requests, isEmpty);
    expect(manager2.taskForEntry('book-fail')!.state,
        DownloadTaskState.failed);

    // Manual retry succeeds.
    await manager2.resume(restored.id);
    await _waitFor(manager2, 'book-fail',
        (t) => t.state == DownloadTaskState.completed);
    expect(adapter2.requests, hasLength(1));
    manager2.dispose();
  });

  test('cancel during extracting ends cancelled and removes orphan files',
      () async {
    final bytes = Uint8List.fromList(List<int>.generate(256, (i) => i % 251));
    final adapter = _TestAdapter(bytes);
    final gate = Completer<void>();
    final manager = newManager(
      adapter,
      runner: (profileId, action) async {
        // Simulate a slow extraction/preparation phase.
        await gate.future;
      },
    );
    final task = await manager.enqueue(
      entryId: 'book-cancel-extract',
      title: 'Cancel Extract Book',
      url: 'http://server/Items/book-cancel-extract/Download',
      headers: const {},
    );
    await _waitFor(manager, 'book-cancel-extract',
        (t) => t.state == DownloadTaskState.extracting);

    await manager.cancel(task.id);
    expect(manager.taskForEntry('book-cancel-extract')!.state,
        DownloadTaskState.cancelled);

    // Let preparation finish after the cancel request.
    gate.complete();
    await _waitUntil(() =>
        !Directory(task.targetDir).existsSync() &&
        !File(task.tempPath).existsSync());
    expect(manager.taskForEntry('book-cancel-extract')!.state,
        DownloadTaskState.cancelled);
    expect(Directory(task.targetDir).existsSync(), isFalse);
    expect(File(task.tempPath).existsSync(), isFalse);
    expect(manager.activeTasks, isEmpty);

    // No shared-cache reference is written for the cancelled download.
    final refsFile = File(p.join(libraryDir.path, '.refs.json'));
    if (refsFile.existsSync()) {
      expect(refsFile.readAsStringSync(), isNot(contains(task.targetDir)));
    }
    manager.dispose();
  });
}
