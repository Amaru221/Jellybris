import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/folder.dart';
import 'package:jellybris/screens/offlineBookReader.dart';
import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/services/download_manager.dart';
import 'package:jellybris/services/download_preparer.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/services/server_reachability.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

class _SimpleAdapter implements HttpClientAdapter {
  final Uint8List payload;
  _SimpleAdapter(this.payload);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final controller = StreamController<Uint8List>();
    scheduleMicrotask(() {
      controller.add(payload);
      controller.close();
    });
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

void main() {
  test('server reachability detects a local TCP server', () async {
    expect(await ServerReachability.isReachable(''), isFalse);
    expect(await ServerReachability.isReachable('not a url'), isFalse);

    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = server.port;
    addTearDown(() async {
      await server.close();
    });
    expect(
      await ServerReachability.isReachable('http://127.0.0.1:$port',
          timeout: const Duration(seconds: 1)),
      isTrue,
    );
    await server.close();
    expect(
      await ServerReachability.isReachable('http://127.0.0.1:$port',
          timeout: const Duration(milliseconds: 300)),
      isFalse,
    );
  });

  testWidgets('offline reader exposes a button to open login while offline',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    var openedLogin = 0;
    final controller = StreamController<List<ConnectivityResult>>.broadcast();
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: OfflineBookReader(
        prefs: prefs,
        onOpenLogin: () => openedLogin++,
        contentLoader: () async => (<Entry>[], <Folder>[]),
        connectivityStream: controller.stream,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('offlineOpenLoginButton')), findsOneWidget);
    await tester.tap(find.byKey(const Key('offlineOpenLoginButton')));
    await tester.pump();
    expect(openedLogin, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    await controller.close();
  });

  test('sync failure without session exposes an actionable error state',
      () async {
    final annotation = AnnotationSyncController(
      runtimeFactory: () async => null,
      onlineStreamFactory: () => const Stream<bool>.empty(),
    );
    final reading = ReadingSyncController(
      runtimeFactory: () async => null,
      onlineStreamFactory: () => const Stream<bool>.empty(),
    );
    addTearDown(annotation.dispose);
    addTearDown(reading.dispose);

    await annotation.onLogin();
    expect(annotation.uiState.phase, AnnotationSyncPhase.error);
    expect(annotation.uiState.errorCode, 'noSession');
    expect(annotation.uiState.errorMessage, isNotEmpty);
    expect(annotation.uiState.recentErrors, isNotEmpty);

    await reading.onLogin();
    expect(reading.uiState.phase, ReadingSyncPhase.error);
    expect(reading.uiState.errorCode, 'noSession');
    expect(reading.uiState.errorMessage, isNotEmpty);
    expect(reading.uiState.recentErrors, isNotEmpty);
  });

  test('download preparation failure reports a write error and fails the task',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('jb_dl_disk_error');
    addTearDown(() async {
      try {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      } catch (_) {}
    });
    final libraryDir = Directory(p.join(tempDir.path, 'library'));
    await libraryDir.create(recursive: true);
    // Block the target folder path with a regular file so preparation fails.
    final targetPath =
        p.join(libraryDir.path, downloadFolderName('book-disk', 'Disk Book'));
    await File(targetPath).writeAsString('blocking file');

    final payload = Uint8List.fromList(List<int>.generate(128, (i) => i % 251));
    final dio = Dio()..httpClientAdapter = _SimpleAdapter(payload);
    final manager = DownloadManager(
      dio: dio,
      libraryDirResolver: () async => libraryDir.path,
      queueFileResolver: () async => p.join(tempDir.path, 'queue.json'),
      sleep: (_) async {},
      maxRetries: 0,
      profileDatabaseRunner: (_, __) async {},
      queueProfileCompletion: ({
        required String profileId,
        required String entryId,
        required String folderPath,
        required String filePath,
      }) async {},
    );
    addTearDown(manager.dispose);
    await manager.enqueue(
      entryId: 'book-disk',
      title: 'Disk Book',
      url: 'http://server/Items/book-disk/Download',
      headers: const {},
      profileId: 'profile-1',
    );
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    DownloadTask? task;
    while (DateTime.now().isBefore(deadline)) {
      task = manager.taskForEntry('book-disk', profileId: 'profile-1');
      if (task != null && task.state == DownloadTaskState.failed) break;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(task, isNotNull);
    expect(task!.state, DownloadTaskState.failed);
    expect(task.error, isNotNull);
    expect(task.error, contains('library folder'));
  });
}
