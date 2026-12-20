import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/services/annotation_sync_engine.dart';
import 'package:jellybris/services/annotation_sync_queue.dart';
import 'package:jellybris/services/annotation_sync_service.dart';
import 'package:jellybris/services/book_annotation_repository.dart';
import 'package:jellybris/services/download_manager.dart';
import 'package:jellybris/services/profile_manager.dart';
import 'package:jellybris/services/profile_switch_coordinator.dart';
import 'package:jellybris/services/reader_settings_controller.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/services/shared_download_cache.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'test_bootstrap.dart';

class _BlockingSynchronizer implements AnnotationSynchronizer {
  final Completer<void> started = Completer<void>();
  final Completer<void> gate = Completer<void>();
  bool _blockFirst = true;
  int calls = 0;

  @override
  Future<AnnotationSyncSummary> sync({
    required String userId,
    String? itemId,
    bool push = true,
    DateTime? sinceOverride,
    CancelToken? cancelToken,
  }) async {
    calls++;
    if (_blockFirst) {
      _blockFirst = false;
      if (!started.isCompleted) started.complete();
      await gate.future;
    }
    return AnnotationSyncSummary(
      serverTime: DateTime.utc(2026, 12, 20, 12, calls),
      pulledCount: 0,
      pushedCount: 0,
      appliedCount: 0,
      conflicts: const [],
    );
  }
}

class _RecordingAnnotationController extends AnnotationSyncController {
  final List<String> events;
  _RecordingAnnotationController(this.events);

  @override
  Future<void> resetForProfileSwitch() async {
    events.add('reset-annotations');
  }

  @override
  Future<void> onLogin() async {
    events.add('login-annotations:${ProfileManager.instance.activeProfileId}');
  }
}

class _RecordingReadingController extends ReadingSyncController {
  final List<String> events;
  _RecordingReadingController(this.events);

  @override
  Future<void> resetForProfileSwitch() async {
    events.add('reset-reading');
  }

  @override
  Future<void> onLogin() async {
    events.add('login-reading:${ProfileManager.instance.activeProfileId}');
  }
}

class _RecordingReaderSettingsController extends ReaderSettingsController {
  final List<String> events;
  _RecordingReaderSettingsController(this.events);

  @override
  Future<void> resetForProfileSwitch() async {
    events.add('reset-settings');
  }

  @override
  Future<void> onLogin() async {
    events.add('login-settings:${ProfileManager.instance.activeProfileId}');
  }
}

class _SlowAdapter implements HttpClientAdapter {
  final Uint8List payload;
  final Duration chunkDelay;
  int requestCount = 0;

  _SlowAdapter(this.payload, {this.chunkDelay = const Duration(milliseconds: 15)});

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestCount++;
    final controller = StreamController<Uint8List>();
    Timer? timer;
    var pos = 0;
    void pump() {
      if (controller.isClosed) return;
      if (pos >= payload.length) {
        controller.close();
        return;
      }
      final end = (pos + 8).clamp(0, payload.length);
      controller.add(payload.sublist(pos, end));
      pos = end;
      timer = Timer(chunkDelay, pump);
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('resetForProfileSwitch waits for in-flight annotation sync and clears state',
      () async {
    await ensureIsarNativeLibrary();
    final tempDir = await Directory.systemTemp.createTemp('jb_switch_annot');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });
    final isar = await Isar.open([BookAnnotationSchema], directory: tempDir.path);
    addTearDown(() async {
      try {
        await isar.close(deleteFromDisk: true);
      } catch (_) {}
    });
    final repository = BookAnnotationRepository(isar);
    final queue = AnnotationSyncQueue(repository);
    final synchronizer = _BlockingSynchronizer();
    final service = AnnotationSyncService(
      engine: synchronizer,
      delay: (_) async {},
    );
    final runtime = AnnotationSyncRuntime(
      userId: 'user-alice',
      service: service,
      queue: queue,
    );
    final controller = AnnotationSyncController(
      runtimeFactory: () async => runtime,
      onlineStreamFactory: () => const Stream<bool>.empty(),
    );
    addTearDown(controller.dispose);

    final loginFuture = controller.onLogin();
    await synchronizer.started.future;
    expect(controller.uiState.phase, AnnotationSyncPhase.syncing);

    var resetDone = false;
    final resetFuture =
        controller.resetForProfileSwitch().then((_) => resetDone = true);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    // The reset is still waiting for the in-flight sync of the old profile.
    expect(resetDone, isFalse);
    expect(controller.uiState.phase, AnnotationSyncPhase.idle);

    synchronizer.gate.complete();
    await loginFuture;
    await resetFuture;
    expect(resetDone, isTrue);
    expect(controller.uiState.phase, AnnotationSyncPhase.idle);
    expect(controller.uiState.pendingCount, 0);
    expect(controller.activeItemId, isNull);

    // New profile sync runs cleanly with the reset controller.
    await controller.onLogin();
    expect(controller.uiState.phase, AnnotationSyncPhase.synced);
    expect(synchronizer.calls, 2);
  });

  test('resetForProfileSwitch waits for in-flight reader settings sync',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final gate = Completer<void>();
    final controller = ReaderSettingsController(
      apiFactory: (prefs) async {
        await gate.future;
        return null;
      },
    );
    addTearDown(controller.dispose);

    final syncFuture = controller.syncNow();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(controller.uiState.phase, ReaderSettingsSyncPhase.syncing);

    var resetDone = false;
    final resetFuture =
        controller.resetForProfileSwitch().then((_) => resetDone = true);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(resetDone, isFalse);
    expect(controller.uiState.phase, ReaderSettingsSyncPhase.idle);

    gate.complete();
    await syncFuture;
    await resetFuture;
    expect(resetDone, isTrue);
    expect(controller.uiState.phase, ReaderSettingsSyncPhase.idle);
  });

  test('coordinator pauses previous profile downloads and switches controllers',
      () async {
    await ensureIsarNativeLibrary();
    final tempDir = await Directory.systemTemp.createTemp('jb_switch_coord');
    final baseDataDir = p.join(tempDir.path, 'data');
    final docsRoot = p.join(tempDir.path, 'docs');
    await Directory(baseDataDir).create(recursive: true);
    await Directory(docsRoot).create(recursive: true);
    profileLibraryRootOverride = docsRoot;
    SharedDownloadCache.rootOverride = p.join(tempDir.path, 'shared');
    ProfileManager.instance.resetForTests();
    addTearDown(() async {
      profileLibraryRootOverride = null;
      SharedDownloadCache.rootOverride = null;
      ProfileManager.instance.resetForTests();
      final existing = Isar.getInstance();
      if (existing != null) {
        try {
          await existing.close();
        } catch (_) {}
      }
      try {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });
    SharedPreferences.setMockInitialValues({
      'server': 'http://jellyfin.local:8096',
      'username': 'alice',
      'UserId': 'user-alice',
      'ServerId': 'server-1',
      'libraryPath': docsRoot,
    });
    final prefs = await SharedPreferences.getInstance();
    final alice = await ProfileManager.instance.initialize(
      baseDataDir: baseDataDir,
      prefs: prefs,
    );
    await ProfileManager.instance.openActiveDatabase(baseDataDir);
    await prefs.setString('username', 'bob');
    await prefs.setString('UserId', 'user-bob');
    final bob = await ProfileManager.instance.onLoginSuccess(
      prefs: prefs,
      baseDataDir: baseDataDir,
      password: 'bob-secret',
      device: 'Test PC',
    );
    await ProfileManager.instance.switchToProfile(
      profileId: alice.id,
      baseDataDir: baseDataDir,
      prefs: prefs,
    );
    expect(ProfileManager.instance.activeProfileId, alice.id);

    final adapter = _SlowAdapter(
        Uint8List.fromList(List<int>.generate(400, (i) => i % 256)));
    final dio = Dio()..httpClientAdapter = adapter;
    final manager = DownloadManager(
      dio: dio,
      queueFileResolver: () async => p.join(tempDir.path, 'queue.json'),
      sleep: (_) async {},
      maxRetries: 0,
    );
    addTearDown(manager.dispose);
    final task = await manager.enqueue(
      entryId: 'book-switch',
      title: 'Switch Book',
      url: 'http://jellyfin.local:8096/Items/book-switch/Download',
      headers: const {'Authorization': 'test'},
      profileId: alice.id,
    );
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (task.state != DownloadTaskState.downloading &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(task.state, DownloadTaskState.downloading);

    final events = <String>[];
    await ProfileSwitchCoordinator.switchToProfile(
      profileId: bob.id,
      baseDataDir: baseDataDir,
      prefs: prefs,
      downloadManager: manager,
      annotationSyncController: _RecordingAnnotationController(events),
      readingSyncController: _RecordingReadingController(events),
      readerSettingsController: _RecordingReaderSettingsController(events),
    );

    // Active profile switched and old profile's download was paused.
    expect(ProfileManager.instance.activeProfileId, bob.id);
    expect(task.state, DownloadTaskState.paused);
    final requestsAfterPause = adapter.requestCount;
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(adapter.requestCount, requestsAfterPause);

    // All controllers were reset before the switch and restarted for Bob.
    expect(events.toSet(), {
      'reset-annotations',
      'reset-reading',
      'reset-settings',
      'login-annotations:${bob.id}',
      'login-reading:${bob.id}',
      'login-settings:${bob.id}',
    });
    expect(events.indexOf('reset-annotations'), lessThan(3));
    expect(
      events.where((e) => e.startsWith('login-')).every((e) => e.endsWith(bob.id)),
      isTrue,
    );
  });
}
