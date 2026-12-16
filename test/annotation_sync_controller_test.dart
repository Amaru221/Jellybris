import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/sync_error_record.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/services/annotation_sync_engine.dart';
import 'package:jellybris/services/annotation_sync_queue.dart';
import 'package:jellybris/services/annotation_sync_service.dart';
import 'package:jellybris/services/book_annotation_repository.dart';

import 'test_bootstrap.dart';

class _FakeSynchronizer implements AnnotationSynchronizer {
  int calls = 0;
  final List<String?> itemIds = <String?>[];
  final List<Object> failures = <Object>[];
  DateTime serverTime = DateTime.utc(2026, 12, 16, 10);

  @override
  Future<AnnotationSyncSummary> sync({
    required String userId,
    String? itemId,
    bool push = true,
    DateTime? sinceOverride,
    CancelToken? cancelToken,
  }) async {
    calls++;
    itemIds.add(itemId);
    if (failures.isNotEmpty) throw failures.removeAt(0);
    final time = serverTime.add(Duration(minutes: calls));
    return AnnotationSyncSummary(
      serverTime: time,
      pulledCount: 0,
      pushedCount: 0,
      appliedCount: 0,
      conflicts: const [],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late Isar isar;
  late BookAnnotationRepository repository;
  late AnnotationSyncQueue queue;
  late _FakeSynchronizer synchronizer;
  late StreamController<bool> connectivityController;
  late AnnotationSyncController controller;
  final fixedNow = DateTime.utc(2026, 12, 16, 10);

  BookAnnotation local(String id, {String itemId = 'item-1'}) => BookAnnotation(
        id: id,
        itemId: itemId,
        userId: 'user-1',
        kind: AnnotationKind.highlight,
        format: 'epub',
        note: 'note-$id',
        createdAt: fixedNow,
        updatedAt: fixedNow,
        dirty: true,
      );

  setUpAll(() async {
    await ensureIsarNativeLibrary();
    tempDir = await Directory.systemTemp.createTemp('jb_sync_controller_test');
    isar = await Isar.open([BookAnnotationSchema], directory: tempDir.path);
  });

  setUp(() async {
    await isar.writeTxn(() => isar.bookAnnotations.clear());
    repository = BookAnnotationRepository(isar, clock: () => fixedNow);
    queue = AnnotationSyncQueue(repository);
    synchronizer = _FakeSynchronizer();
    connectivityController = StreamController<bool>.broadcast();
    final service = AnnotationSyncService(
      engine: synchronizer,
      delay: (duration) async {},
    );
    final runtime = AnnotationSyncRuntime(
      userId: 'user-1',
      service: service,
      queue: queue,
    );
    controller = AnnotationSyncController(
      runtimeFactory: () async => runtime,
      onlineStreamFactory: () => connectivityController.stream,
      localChangeDebounce: Duration.zero,
    );
  });

  tearDown(() async {
    controller.dispose();
    await connectivityController.close();
  });

  tearDownAll(() async {
    await isar.close(deleteFromDisk: true);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('onLogin syncs all annotations and stores synced state', () async {
    await controller.onLogin();

    expect(synchronizer.calls, 1);
    expect(synchronizer.itemIds.single, isNull);
    expect(controller.uiState.phase, AnnotationSyncPhase.synced);
    expect(controller.uiState.errorMessage, isNull);
    expect(controller.uiState.lastSyncedAt, isNotNull);
    expect(controller.syncGeneration, 1);
    await controller.startConnectivityRecovery();
  });

  test('onBookOpened flushes the global pending queue after the book sync',
      () async {
    await queue.enqueueUpsert(local('a1'));

    await controller.onBookOpened(itemId: 'item-1');

    expect(synchronizer.calls, 2);
    expect(synchronizer.itemIds, <String?>['item-1', null]);
    expect(controller.uiState.phase, AnnotationSyncPhase.synced);
    expect(controller.uiState.pendingCount, 1);
    expect(controller.activeItemId, 'item-1');
  });

  test('missing plugin switches to degraded mode without throwing', () async {
    await queue.enqueueUpsert(local('a1'));
    synchronizer.failures.add(const AnnotationApiException(
      'plugin missing',
      kind: AnnotationApiErrorKind.pluginUnavailable,
      statusCode: 404,
    ));

    await controller.onBookOpened(itemId: 'item-1');

    expect(controller.uiState.phase, AnnotationSyncPhase.pluginUnavailable);
    expect(controller.uiState.isDegraded, isTrue);
    expect(controller.uiState.isPluginUnavailable, isTrue);
    expect(
      controller.uiState.errorMessage,
      contains('plugin Jellybris'),
    );
    expect(controller.uiState.pendingCount, 1);
  });

  test('manual retry flushes the global queue and clears error', () async {
    synchronizer.failures.add(const AnnotationApiException(
      'forbidden',
      kind: AnnotationApiErrorKind.forbidden,
      statusCode: 403,
    ));

    await controller.onBookOpened(itemId: 'item-1');
    expect(controller.uiState.phase, AnnotationSyncPhase.error);
    expect(controller.uiState.errorMessage, contains('No tienes acceso'));

    await controller.retry();
    expect(controller.uiState.phase, AnnotationSyncPhase.synced);
    expect(controller.uiState.errorMessage, isNull);
    expect(synchronizer.calls, 2);
    expect(synchronizer.itemIds, <String?>['item-1', null]);
  });

  test('onLocalChange updates pending count and triggers debounced sync',
      () async {
    await queue.enqueueUpsert(local('a1'));
    await controller.onLocalChange(itemId: 'item-1');
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(synchronizer.calls, 1);
    expect(synchronizer.itemIds.single, isNull);
    expect(controller.uiState.phase, AnnotationSyncPhase.synced);
    expect(controller.uiState.pendingCount, 1);
  });

  test('connectivity recovery triggers sync and updates controller state',
      () async {
    await controller.startConnectivityRecovery();

    connectivityController.add(true);
    await Future<void>.delayed(Duration.zero);
    expect(synchronizer.calls, 0);

    connectivityController.add(false);
    connectivityController.add(true);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(synchronizer.calls, 1);
    expect(controller.uiState.phase, AnnotationSyncPhase.synced);
    expect(controller.syncGeneration, 1);
  });

  test('records recent errors with code and keeps history after recovery',
      () async {
    synchronizer.failures.add(const AnnotationApiException(
      'plugin missing',
      kind: AnnotationApiErrorKind.pluginUnavailable,
      statusCode: 404,
    ));

    await controller.onBookOpened(itemId: 'item-1');

    expect(controller.uiState.phase, AnnotationSyncPhase.pluginUnavailable);
    expect(controller.uiState.errorCode, 'pluginUnavailable');
    expect(controller.uiState.recentErrors, hasLength(1));
    expect(controller.uiState.recentErrors.single.source,
        SyncErrorSource.annotations);
    expect(controller.uiState.recentErrors.single.code, 'pluginUnavailable');
    expect(controller.uiState.recentErrors.single.message,
        contains('plugin Jellybris'));

    await controller.retry();
    expect(controller.uiState.phase, AnnotationSyncPhase.synced);
    expect(controller.uiState.errorCode, isNull);
    expect(controller.uiState.recentErrors, hasLength(1));
  });

  test('syncNow is global and retryItem targets a single book', () async {
    await controller.onBookOpened(itemId: 'item-1');
    await controller.syncNow();
    await controller.retryItem('item-2');

    expect(synchronizer.itemIds, <String?>['item-1', null, 'item-2']);
  });
}
