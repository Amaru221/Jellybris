import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/favorite_dto.dart';
import 'package:jellybris/models/favorite_local.dart';
import 'package:jellybris/models/reading_sync_dto.dart';
import 'package:jellybris/models/reading_sync_local.dart';
import 'package:jellybris/models/sync_error_record.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/reading_sync_api.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/services/reading_sync_engine.dart';
import 'package:jellybris/services/reading_sync_repository.dart';
import 'package:jellybris/services/reading_sync_service.dart';

import 'test_bootstrap.dart';

const _user = '11111111-1111-1111-1111-111111111111';
const _item = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _item2 = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';

class _FakeReadingSyncApi extends ReadingSyncApi {
  _FakeReadingSyncApi()
      : super(
          session: const AnnotationApiSession(
            serverUrl: 'http://fake-jellyfin',
            accessToken: 'token',
          ),
        );

  final Map<String, ReadingProgressDto> progress = {};
  final Map<String, ClientDataBlobDto> blobs = {};
  final Map<String, FavoriteDto> favorites = {};
  final List<String> calls = [];
  bool unavailable = false;
  DateTime now = DateTime.utc(2026, 12, 16, 10, 5);

  void _check(String call) {
    calls.add(call);
    if (unavailable) {
      throw const AnnotationApiException(
        'plugin missing',
        kind: AnnotationApiErrorKind.pluginUnavailable,
        statusCode: 404,
      );
    }
  }

  ReadingProgressWriteResult _putProgress(ReadingProgressDto incoming) {
    final existing = progress[incoming.itemId];
    final incomingTime = incoming.lastReadAt ?? now;
    if (existing != null &&
        existing.lastReadAt != null &&
        existing.lastReadAt!.isAfter(incomingTime)) {
      return ReadingProgressWriteResult(progress: existing, conflict: true);
    }
    final saved = incoming.copyWith(
      userId: _user,
      updatedAt: now,
      revision: (existing?.revision ?? 0) + 1,
      lastReadAt: incomingTime,
    );
    progress[incoming.itemId] = saved;
    return ReadingProgressWriteResult(progress: saved, conflict: false);
  }

  ClientDataBlobWriteResult _putBlob(ClientDataBlobDto incoming) {
    final existing = blobs[incoming.itemId];
    if (existing != null && existing.updatedAt.isAfter(incoming.updatedAt)) {
      return ClientDataBlobWriteResult(blob: existing, conflict: true);
    }
    final saved = incoming.copyWith(
      userId: _user,
      serverUpdatedAt: now,
      revision: (existing?.revision ?? 0) + 1,
    );
    blobs[incoming.itemId] = saved;
    return ClientDataBlobWriteResult(blob: saved, conflict: false);
  }

  @override
  Future<List<ReadingProgressDto>> getAllProgress({dynamic cancelToken}) async {
    _check('getAllProgress');
    return progress.values.toList();
  }

  @override
  Future<ReadingProgressDto?> getProgress(String itemId,
      {dynamic cancelToken}) async {
    _check('getProgress:$itemId');
    return progress[itemId];
  }

  @override
  Future<ClientDataBlobDto?> getBlob(String itemId,
      {dynamic cancelToken}) async {
    _check('getBlob:$itemId');
    return blobs[itemId];
  }

  @override
  Future<ReadingProgressWriteResult> putProgress(
    ReadingProgressDto value, {
    dynamic cancelToken,
  }) async {
    _check('putProgress:${value.itemId}');
    return _putProgress(value);
  }

  @override
  Future<ClientDataBlobWriteResult> putBlob(
    ClientDataBlobDto value, {
    dynamic cancelToken,
  }) async {
    _check('putBlob:${value.itemId}');
    return _putBlob(value);
  }

  @override
  Future<ReadingProgressBatchResponse> putProgressBatch(
    List<ReadingProgressDto> changes, {
    dynamic cancelToken,
  }) async {
    _check('putProgressBatch:${changes.length}');
    var applied = 0;
    var conflicts = 0;
    final results = <ReadingProgressBatchResult>[];
    for (final change in changes) {
      final res = _putProgress(change);
      if (res.conflict) {
        conflicts++;
      } else {
        applied++;
      }
      results.add(ReadingProgressBatchResult(
        itemId: change.itemId,
        conflict: res.conflict,
        progress: res.progress,
      ));
    }
    return ReadingProgressBatchResponse(
        applied: applied, conflicts: conflicts, results: results);
  }

  @override
  Future<ClientDataBlobBatchResponse> putBlobBatch(
    List<ClientDataBlobDto> changes, {
    dynamic cancelToken,
  }) async {
    _check('putBlobBatch:${changes.length}');
    var applied = 0;
    var conflicts = 0;
    final results = <ClientDataBlobBatchResult>[];
    for (final change in changes) {
      final res = _putBlob(change);
      if (res.conflict) {
        conflicts++;
      } else {
        applied++;
      }
      results.add(ClientDataBlobBatchResult(
        itemId: change.itemId,
        conflict: res.conflict,
        blob: res.blob,
      ));
    }
    return ClientDataBlobBatchResponse(
        applied: applied, conflicts: conflicts, results: results);
  }

  FavoriteWriteResult _putFavorite(FavoriteDto incoming) {
    final existing = favorites[incoming.itemId];
    if (existing != null && existing.updatedAt.isAfter(incoming.updatedAt)) {
      return FavoriteWriteResult(favorite: existing, conflict: true);
    }
    final saved = incoming.copyWith(
      userId: _user,
      itemId: incoming.itemId,
      deviceId: incoming.deviceId.isEmpty ? 'server-device' : incoming.deviceId,
      serverUpdatedAt: now,
      revision: (existing?.revision ?? 0) + 1,
    );
    favorites[incoming.itemId] = saved;
    return FavoriteWriteResult(favorite: saved, conflict: false);
  }

  @override
  Future<List<FavoriteDto>> getFavorites({dynamic cancelToken}) async {
    _check('getFavorites');
    return favorites.values.toList();
  }

  @override
  Future<FavoriteDto?> getFavorite(String itemId, {dynamic cancelToken}) async {
    _check('getFavorite:$itemId');
    return favorites[itemId];
  }

  @override
  Future<FavoriteWriteResult> putFavorite(FavoriteDto favorite,
      {dynamic cancelToken}) async {
    _check('putFavorite:${favorite.itemId}');
    return _putFavorite(favorite);
  }

  @override
  Future<FavoriteBatchResponse> putFavoriteBatch(List<FavoriteDto> changes,
      {dynamic cancelToken}) async {
    _check('putFavoriteBatch:${changes.length}');
    var applied = 0;
    var conflicts = 0;
    final results = <FavoriteBatchResult>[];
    for (final change in changes) {
      final res = _putFavorite(change);
      if (res.conflict) {
        conflicts++;
      } else {
        applied++;
      }
      results.add(FavoriteBatchResult(
        itemId: change.itemId,
        conflict: res.conflict,
        favorite: res.favorite,
      ));
    }
    return FavoriteBatchResponse(
        applied: applied, conflicts: conflicts, results: results);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late Isar isar;
  late DateTime now;
  late ReadingSyncRepository repository;
  late _FakeReadingSyncApi api;
  late ReadingSyncRuntime runtime;
  late StreamController<bool> connectivity;

  setUpAll(() async {
    await ensureIsarNativeLibrary();
    tempDir =
        await Directory.systemTemp.createTemp('jb_reading_sync_controller');
    isar = await Isar.open(
      [
        ReadingProgressLocalSchema,
        ClientDataBlobLocalSchema,
        FavoriteLocalSchema,
        EntrySchema
      ],
      directory: tempDir.path,
    );
  });

  tearDownAll(() async {
    await isar.close(deleteFromDisk: true);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  setUp(() async {
    await isar.writeTxn(() async {
      await isar.readingProgressLocals.clear();
      await isar.clientDataBlobLocals.clear();
      await isar.entrys.clear();
      await isar.favoriteLocals.clear();
    });
    now = DateTime.utc(2026, 12, 16, 12);
    repository = ReadingSyncRepository(isar, clock: () => now);
    api = _FakeReadingSyncApi();
    final engine = ReadingSyncEngine(
      api: api,
      repository: repository,
      clock: () => now,
    );
    final service = ReadingSyncService(
      engine: engine,
      delay: (_) async {},
    );
    runtime = ReadingSyncRuntime(
      userId: _user,
      deviceId: 'device-1',
      service: service,
      engine: engine,
      repository: repository,
    );
    connectivity = StreamController<bool>.broadcast();
  });

  tearDown(() async {
    await connectivity.close();
  });

  ReadingSyncController createController({bool hasRuntime = true}) =>
      ReadingSyncController(
        runtimeFactory: () async => hasRuntime ? runtime : null,
        onlineStreamFactory: () => connectivity.stream,
        clock: () => now,
        localChangeDebounce: Duration.zero,
      );

  Future<void> waitUntil(FutureOr<bool> Function() condition) async {
    final deadline = DateTime.now().add(const Duration(seconds: 3));
    while (DateTime.now().isBefore(deadline)) {
      if (await condition()) return;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  test('onLogin pushes pending progress and blobs to the plugin', () async {
    await repository.saveLocalProgress(
      userId: _user,
      progress: ReadingProgressDto(
        itemId: _item,
        percentage: 42,
        lastReadAt: DateTime.utc(2026, 12, 16, 11),
        updatedAt: DateTime.utc(2026, 12, 16, 11),
      ),
    );
    await repository.saveLocalBlob(
      userId: _user,
      blob: ClientDataBlobDto(
        itemId: _item,
        data: <String, dynamic>{'theme': 'sepia'},
        updatedAt: DateTime.utc(2026, 12, 16, 11),
        serverUpdatedAt: DateTime.utc(2026, 12, 16, 11),
      ),
    );
    final controller = createController();
    addTearDown(controller.dispose);

    await controller.onLogin();

    expect(controller.uiState.phase, ReadingSyncPhase.synced);
    expect(controller.uiState.pendingCount, 0);
    expect(controller.uiState.lastSyncedAt, isNotNull);
    expect(controller.syncGeneration, 1);
    expect(api.calls, containsAll(['putProgressBatch:1', 'putBlobBatch:1']));
    expect(api.progress[_item]!.percentage, 42);
    expect(await repository.pendingCount(_user), 0);
  });

  test('manual progress preserves metadata and syncs completion', () async {
    await repository.saveLocalProgress(
      userId: _user,
      dirty: false,
      progress: ReadingProgressDto(
        itemId: _item,
        percentage: 16.625,
        position: 'epubcfi(/6/20!/4/2/1:0)',
        chapterTitle: 'Capítulo V',
        lastReadAt: DateTime.utc(2026, 12, 16, 16, 36),
        updatedAt: DateTime.utc(2026, 12, 16, 17, 36),
        revision: 40,
      ),
    );
    final controller = createController();
    addTearDown(controller.dispose);

    await controller.onProgressChanged(
      itemId: _item,
      percentage: 100,
      position: 'epubcfi(/6/20!/4/2/1:0)',
      isFinished: true,
      preserveMetadata: true,
    );
    await waitUntil(() async =>
        api.progress[_item]?.percentage == 100 &&
        await repository.pendingCount(_user) == 0);

    final localProgress = await repository.getProgress(_user, _item);
    expect(localProgress!.percentage, 100);
    expect(localProgress.isFinished, isTrue);
    expect(localProgress.position, 'epubcfi(/6/20!/4/2/1:0)');
    expect(localProgress.chapterTitle, 'Capítulo V');
    expect(api.progress[_item]!.percentage, 100);
    expect(api.progress[_item]!.isFinished, isTrue);
  });

  test('onProgressChanged and onBlobChanged persist locally and sync',
      () async {
    final controller = createController();
    addTearDown(controller.dispose);

    await controller.onProgressChanged(
      itemId: _item,
      percentage: 63.5,
      position: 'epubcfi(/6/8!/4/2/1:0)',
      currentPage: 12,
      totalPages: 40,
      chapterIndex: 2,
      chapterTitle: 'Chapter 3',
    );
    await waitUntil(() async =>
        controller.uiState.phase == ReadingSyncPhase.synced &&
        controller.uiState.pendingCount == 0 &&
        await repository.pendingCount(_user) == 0);

    final localProgress = await repository.getProgress(_user, _item);
    expect(localProgress!.percentage, 63.5);
    expect(localProgress.position, 'epubcfi(/6/8!/4/2/1:0)');
    expect(localProgress.currentPage, 12);
    expect(localProgress.totalPages, 40);
    expect(localProgress.chapterTitle, 'Chapter 3');
    expect(localProgress.deviceId, 'device-1');
    expect(localProgress.lastReadAt, now);
    expect(api.progress[_item]!.percentage, 63.5);
    expect(controller.uiState.phase, ReadingSyncPhase.synced);
    expect(controller.uiState.pendingCount, 0);

    await controller.onBlobChanged(
      itemId: _item,
      data: <String, dynamic>{
        'theme': 'night',
        'quotes': [1, 2]
      },
    );
    await waitUntil(() async =>
        api.blobs[_item] != null && await repository.pendingCount(_user) == 0);

    final localBlob = await repository.getBlob(_user, _item);
    expect((localBlob!.data as Map)['theme'], 'night');
    expect(api.blobs[_item] != null, isTrue);
    expect((api.blobs[_item]!.data as Map)['quotes'], [1, 2]);
    expect(await repository.pendingCount(_user), 0);
  });

  test('onBookOpened pulls remote progress and applies to Entry', () async {
    api.progress[_item] = ReadingProgressDto(
      userId: _user,
      itemId: _item,
      percentage: 55,
      position: 'remote-cfi',
      currentPage: 11,
      totalPages: 20,
      lastReadAt: DateTime.utc(2026, 12, 16, 10),
      updatedAt: DateTime.utc(2026, 12, 16, 10),
      revision: 3,
    );
    await isar.writeTxn(() => isar.entrys.put(Entry(
          id: _item,
          title: 'Book',
          description: '',
          imagePath: '',
          releaseDate: '',
          path: '',
          url: '',
          tags: const [],
          rating: 0,
          downloaded: true,
          folderPath: '',
          filePath: '',
        )));
    final controller = createController();
    addTearDown(controller.dispose);

    await controller.onBookOpened(itemId: _item);

    expect(controller.activeItemId, _item);
    expect(controller.uiState.phase, ReadingSyncPhase.synced);
    final entry = await isar.entrys.where().idEqualTo(_item).findFirst();
    expect(entry!.progress, 55);
    expect(entry.epubCfi, 'remote-cfi');
    expect(entry.pageNum, 11);
    expect((await repository.getProgress(_user, _item))!.revision, 3);
  });

  test('missing plugin enters degraded mode and retry recovers', () async {
    await repository.saveLocalProgress(
      userId: _user,
      progress: ReadingProgressDto(
        itemId: _item,
        percentage: 20,
        lastReadAt: now,
        updatedAt: now,
      ),
    );
    api.unavailable = true;
    final controller = createController();
    addTearDown(controller.dispose);

    await controller.onBookOpened(itemId: _item);

    expect(controller.uiState.phase, ReadingSyncPhase.pluginUnavailable);
    expect(controller.uiState.isDegraded, isTrue);
    expect(controller.uiState.isPluginUnavailable, isTrue);
    expect(controller.uiState.errorMessage, contains('plugin Jellybris'));
    expect(controller.uiState.pendingCount, 1);
    expect(await repository.pendingProgressCount(_user), 1);

    api.unavailable = false;
    await controller.retry();
    expect(controller.uiState.phase, ReadingSyncPhase.synced);
    expect(controller.uiState.errorMessage, isNull);
    expect(controller.uiState.pendingCount, 0);
    expect(api.progress[_item]!.percentage, 20);
  });

  test('without Jellyfin session hooks degrade safely', () async {
    final controller = createController(hasRuntime: false);
    addTearDown(controller.dispose);

    await controller.onLogin();
    expect(controller.uiState.phase, ReadingSyncPhase.error);
    expect(controller.uiState.errorMessage, contains('sesión'));

    await controller.onProgressChanged(itemId: _item, percentage: 10);
    expect(await repository.pendingCount(_user), 0);
  });

  test('retry flushes pending changes from other books globally', () async {
    await repository.saveLocalProgress(
      userId: _user,
      progress: ReadingProgressDto(
        itemId: _item2,
        percentage: 40,
        lastReadAt: now,
        updatedAt: now,
      ),
    );
    final controller = createController();
    addTearDown(controller.dispose);

    await controller.retry();

    expect(controller.uiState.phase, ReadingSyncPhase.synced);
    expect(controller.uiState.pendingCount, 0);
    expect(api.progress[_item2]!.percentage, 40);
    expect(await repository.pendingCount(_user), 0);
  });

  test('connectivity recovery syncs pending changes when back online',
      () async {
    await repository.saveLocalProgress(
      userId: _user,
      progress: ReadingProgressDto(
        itemId: _item,
        percentage: 33,
        lastReadAt: now,
        updatedAt: now,
      ),
    );
    final controller = createController();
    addTearDown(controller.dispose);
    await controller.startConnectivityRecovery();

    connectivity.add(false);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(api.calls, isEmpty);

    connectivity.add(true);
    await waitUntil(() =>
        api.calls.contains('putProgressBatch:1') &&
        controller.uiState.phase == ReadingSyncPhase.synced);

    expect(api.calls, contains('putProgressBatch:1'));
    expect(controller.uiState.phase, ReadingSyncPhase.synced);
    expect(controller.uiState.pendingCount, 0);
    expect(api.progress[_item]!.percentage, 33);
  });

  test('records error code and recent error history after recovery', () async {
    await repository.saveLocalProgress(
      userId: _user,
      progress: ReadingProgressDto(
        itemId: _item,
        percentage: 20,
        lastReadAt: now,
        updatedAt: now,
      ),
    );
    api.unavailable = true;
    final controller = createController();
    addTearDown(controller.dispose);

    await controller.onLogin();

    expect(controller.uiState.phase, ReadingSyncPhase.pluginUnavailable);
    expect(controller.uiState.errorCode, 'pluginUnavailable');
    expect(controller.uiState.recentErrors, hasLength(1));
    expect(
        controller.uiState.recentErrors.single.source, SyncErrorSource.reading);
    expect(controller.uiState.recentErrors.single.code, 'pluginUnavailable');

    api.unavailable = false;
    await controller.retry();
    expect(controller.uiState.phase, ReadingSyncPhase.synced);
    expect(controller.uiState.errorCode, isNull);
    expect(controller.uiState.recentErrors, hasLength(1));
  });

  test('retryItem targets a single book from diagnostics', () async {
    final controller = createController();
    addTearDown(controller.dispose);

    await controller.retryItem(_item);

    expect(controller.uiState.phase, ReadingSyncPhase.synced);
    expect(api.calls.any((call) => call.contains(_item)), isTrue);
  });
}
