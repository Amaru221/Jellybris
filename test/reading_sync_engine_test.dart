import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/favorite_dto.dart';
import 'package:jellybris/models/favorite_local.dart';
import 'package:jellybris/models/reading_sync_dto.dart';
import 'package:jellybris/models/reading_sync_local.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/reading_sync_api.dart';
import 'package:jellybris/services/reading_sync_engine.dart';
import 'package:jellybris/services/reading_sync_repository.dart';

import 'test_bootstrap.dart';

const _user = '11111111-1111-1111-1111-111111111111';
const _item1 = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _item2 = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';

class _FakeReadingSyncApi extends ReadingSyncApi {
  _FakeReadingSyncApi()
      : super(
          session: const AnnotationApiSession(
            serverUrl: 'http://fake-jellyfin',
            accessToken: 'token',
          ),
        );

  final Map<String, ReadingProgressDto> serverProgress = {};
  final Map<String, ClientDataBlobDto> serverBlobs = {};
  final Map<String, FavoriteDto> serverFavorites = {};
  final List<String> calls = [];
  bool unavailable = false;
  DateTime now = DateTime.utc(2026, 12, 16, 10, 30);

  void _checkAvailable(String call) {
    calls.add(call);
    if (unavailable) {
      throw const AnnotationApiException(
        'plugin missing',
        kind: AnnotationApiErrorKind.pluginUnavailable,
        statusCode: 404,
      );
    }
  }

  ReadingProgressWriteResult _applyProgress(ReadingProgressDto progress) {
    final existing = serverProgress[progress.itemId];
    final incoming = progress.lastReadAt ?? now;
    if (existing != null &&
        existing.lastReadAt != null &&
        existing.lastReadAt!.isAfter(incoming)) {
      return ReadingProgressWriteResult(progress: existing, conflict: true);
    }
    final saved = progress.copyWith(
      userId: _user,
      itemId: progress.itemId,
      deviceId: progress.deviceId.isEmpty ? 'server-device' : progress.deviceId,
      lastReadAt: incoming,
      updatedAt: now,
      revision: (existing?.revision ?? 0) + 1,
    );
    serverProgress[progress.itemId] = saved;
    return ReadingProgressWriteResult(progress: saved, conflict: false);
  }

  ClientDataBlobWriteResult _applyBlob(ClientDataBlobDto blob) {
    final existing = serverBlobs[blob.itemId];
    if (existing != null && existing.updatedAt.isAfter(blob.updatedAt)) {
      return ClientDataBlobWriteResult(blob: existing, conflict: true);
    }
    final saved = blob.copyWith(
      userId: _user,
      itemId: blob.itemId,
      deviceId: blob.deviceId.isEmpty ? 'server-device' : blob.deviceId,
      serverUpdatedAt: now,
      revision: (existing?.revision ?? 0) + 1,
    );
    serverBlobs[blob.itemId] = saved;
    return ClientDataBlobWriteResult(blob: saved, conflict: false);
  }

  @override
  Future<List<ReadingProgressDto>> getAllProgress({dynamic cancelToken}) async {
    _checkAvailable('getAllProgress');
    return serverProgress.values.toList();
  }

  @override
  Future<ReadingProgressDto?> getProgress(String itemId,
      {dynamic cancelToken}) async {
    _checkAvailable('getProgress:$itemId');
    return serverProgress[itemId];
  }

  @override
  Future<ClientDataBlobDto?> getBlob(String itemId,
      {dynamic cancelToken}) async {
    _checkAvailable('getBlob:$itemId');
    return serverBlobs[itemId];
  }

  @override
  Future<ReadingProgressWriteResult> putProgress(
    ReadingProgressDto progress, {
    dynamic cancelToken,
  }) async {
    _checkAvailable('putProgress:${progress.itemId}');
    return _applyProgress(progress);
  }

  @override
  Future<ClientDataBlobWriteResult> putBlob(
    ClientDataBlobDto blob, {
    dynamic cancelToken,
  }) async {
    _checkAvailable('putBlob:${blob.itemId}');
    return _applyBlob(blob);
  }

  @override
  Future<ReadingProgressBatchResponse> putProgressBatch(
    List<ReadingProgressDto> changes, {
    dynamic cancelToken,
  }) async {
    _checkAvailable('putProgressBatch:${changes.length}');
    var applied = 0;
    var conflicts = 0;
    final results = <ReadingProgressBatchResult>[];
    for (final change in changes) {
      final result = _applyProgress(change);
      if (result.conflict) {
        conflicts++;
      } else {
        applied++;
      }
      results.add(ReadingProgressBatchResult(
        itemId: change.itemId,
        conflict: result.conflict,
        progress: result.progress,
      ));
    }
    return ReadingProgressBatchResponse(
      applied: applied,
      conflicts: conflicts,
      results: results,
    );
  }

  @override
  Future<ClientDataBlobBatchResponse> putBlobBatch(
    List<ClientDataBlobDto> changes, {
    dynamic cancelToken,
  }) async {
    _checkAvailable('putBlobBatch:${changes.length}');
    var applied = 0;
    var conflicts = 0;
    final results = <ClientDataBlobBatchResult>[];
    for (final change in changes) {
      final result = _applyBlob(change);
      if (result.conflict) {
        conflicts++;
      } else {
        applied++;
      }
      results.add(ClientDataBlobBatchResult(
        itemId: change.itemId,
        conflict: result.conflict,
        blob: result.blob,
      ));
    }
    return ClientDataBlobBatchResponse(
      applied: applied,
      conflicts: conflicts,
      results: results,
    );
  }

  FavoriteWriteResult _applyFavorite(FavoriteDto favorite) {
    final existing = serverFavorites[favorite.itemId];
    if (existing != null && existing.updatedAt.isAfter(favorite.updatedAt)) {
      return FavoriteWriteResult(favorite: existing, conflict: true);
    }
    final saved = favorite.copyWith(
      userId: _user,
      itemId: favorite.itemId,
      deviceId: favorite.deviceId.isEmpty ? 'server-device' : favorite.deviceId,
      serverUpdatedAt: now,
      revision: (existing?.revision ?? 0) + 1,
    );
    serverFavorites[favorite.itemId] = saved;
    return FavoriteWriteResult(favorite: saved, conflict: false);
  }

  @override
  Future<List<FavoriteDto>> getFavorites({dynamic cancelToken}) async {
    _checkAvailable('getFavorites');
    return serverFavorites.values.toList();
  }

  @override
  Future<FavoriteDto?> getFavorite(String itemId, {dynamic cancelToken}) async {
    _checkAvailable('getFavorite:$itemId');
    return serverFavorites[itemId];
  }

  @override
  Future<FavoriteWriteResult> putFavorite(FavoriteDto favorite,
      {dynamic cancelToken}) async {
    _checkAvailable('putFavorite:${favorite.itemId}');
    return _applyFavorite(favorite);
  }

  @override
  Future<FavoriteBatchResponse> putFavoriteBatch(List<FavoriteDto> changes,
      {dynamic cancelToken}) async {
    _checkAvailable('putFavoriteBatch:${changes.length}');
    var applied = 0;
    var conflicts = 0;
    final results = <FavoriteBatchResult>[];
    for (final change in changes) {
      final result = _applyFavorite(change);
      if (result.conflict) {
        conflicts++;
      } else {
        applied++;
      }
      results.add(FavoriteBatchResult(
        itemId: change.itemId,
        conflict: result.conflict,
        favorite: result.favorite,
      ));
    }
    return FavoriteBatchResponse(
      applied: applied,
      conflicts: conflicts,
      results: results,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late Isar isar;
  late DateTime now;
  late ReadingSyncRepository repository;
  late _FakeReadingSyncApi api;
  late ReadingSyncEngine engine;

  setUpAll(() async {
    await ensureIsarNativeLibrary();
    tempDir = await Directory.systemTemp.createTemp('jb_reading_sync_engine');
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
    engine = ReadingSyncEngine(
      api: api,
      repository: repository,
      clock: () => now,
    );
  });

  test('syncBook pulls remote progress and blob and applies to Entry',
      () async {
    api.serverProgress[_item1] = ReadingProgressDto(
      userId: _user,
      itemId: _item1,
      percentage: 35,
      position: 'remote-cfi',
      currentPage: 7,
      totalPages: 20,
      deviceId: 'other-device',
      lastReadAt: DateTime.utc(2026, 12, 15, 9),
      updatedAt: DateTime.utc(2026, 12, 15, 9),
      revision: 4,
    );
    api.serverBlobs[_item1] = ClientDataBlobDto(
      userId: _user,
      itemId: _item1,
      data: <String, dynamic>{'theme': 'sepia'},
      deviceId: 'other-device',
      updatedAt: DateTime.utc(2026, 12, 15, 9),
      serverUpdatedAt: DateTime.utc(2026, 12, 15, 9),
      revision: 2,
    );
    await isar.writeTxn(() => isar.entrys.put(Entry(
          id: _item1,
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

    final summary = await engine.syncBook(userId: _user, itemId: _item1);

    expect(api.calls,
        ['getProgress:$_item1', 'getBlob:$_item1', 'getFavorite:$_item1']);
    expect(summary.pulled, 2);
    expect(summary.pushedProgress, 0);
    expect(await repository.pendingCount(_user), 0);
    final localProgress = await repository.getProgress(_user, _item1);
    expect(localProgress!.percentage, 35);
    expect(localProgress.position, 'remote-cfi');
    expect(localProgress.revision, 4);
    final localBlob = await repository.getBlob(_user, _item1);
    expect((localBlob!.data as Map)['theme'], 'sepia');
    final entry = await isar.entrys.where().idEqualTo(_item1).findFirst();
    expect(entry!.progress, 35);
    expect(entry.epubCfi, 'remote-cfi');
    expect(entry.pageNum, 7);
  });

  test(
      'syncBook pushes dirty local progress and merges 409 without losing data',
      () async {
    await repository.saveLocalProgress(
      userId: _user,
      progress: ReadingProgressDto(
        itemId: _item1,
        percentage: 70,
        position: 'local-cfi',
        isFinished: true,
        lastReadAt: DateTime.utc(2026, 12, 16, 9),
        updatedAt: DateTime.utc(2026, 12, 16, 9),
        revision: 1,
      ),
    );
    api.serverProgress[_item1] = ReadingProgressDto(
      userId: _user,
      itemId: _item1,
      percentage: 60,
      position: 'server-cfi',
      isFinished: false,
      lastReadAt: DateTime.utc(2026, 12, 16, 10),
      updatedAt: DateTime.utc(2026, 12, 16, 10),
      revision: 2,
    );

    final summary = await engine.syncBook(userId: _user, itemId: _item1);

    expect(
      api.calls,
      [
        'getProgress:$_item1',
        'putProgress:$_item1',
        'putProgress:$_item1',
        'getBlob:$_item1',
        'getFavorite:$_item1'
      ],
    );
    expect(summary.conflicts, 1);
    expect(summary.pushedProgress, 1);
    expect(await repository.pendingProgressCount(_user), 0);
    final local = await repository.getProgress(_user, _item1);
    expect(local!.percentage, 70);
    expect(local.isFinished, isTrue);
    expect(local.position, 'local-cfi');
    expect(local.revision, 3);
    expect(api.serverProgress[_item1]!.percentage, 70);
    expect(api.serverProgress[_item1]!.isFinished, isTrue);
    expect(api.serverProgress[_item1]!.position, 'local-cfi');
  });

  test('syncBook pushes dirty blob and merges 409 preserving local-only JSON',
      () async {
    await repository.saveLocalBlob(
      userId: _user,
      blob: ClientDataBlobDto(
        itemId: _item1,
        data: <String, dynamic>{'theme': 'dark', 'localOnly': true},
        deviceId: 'device-1',
        updatedAt: DateTime.utc(2026, 12, 16, 9),
        serverUpdatedAt: DateTime.utc(2026, 12, 16, 9),
        revision: 1,
      ),
    );
    api.serverBlobs[_item1] = ClientDataBlobDto(
      userId: _user,
      itemId: _item1,
      data: <String, dynamic>{'theme': 'sepia', 'serverOnly': true},
      updatedAt: DateTime.utc(2026, 12, 16, 10),
      serverUpdatedAt: DateTime.utc(2026, 12, 16, 10),
      revision: 2,
    );

    final summary = await engine.syncBook(userId: _user, itemId: _item1);

    expect(summary.conflicts, 1);
    expect(summary.pushedBlobs, 1);
    expect(await repository.pendingBlobCount(_user), 0);
    final local = await repository.getBlob(_user, _item1);
    final data = local!.data as Map<String, dynamic>;
    expect(data['theme'], 'sepia');
    expect(data['localOnly'], isTrue);
    expect(data['serverOnly'], isTrue);
    expect(local.revision, 3);
    final serverData = api.serverBlobs[_item1]!.data as Map<String, dynamic>;
    expect(serverData['localOnly'], isTrue);
  });

  test('syncPending batches progress and blobs, merging conflicts and retrying',
      () async {
    await repository.saveLocalProgress(
      userId: _user,
      progress: ReadingProgressDto(
        itemId: _item1,
        percentage: 20,
        lastReadAt: DateTime.utc(2026, 12, 16, 9),
        updatedAt: DateTime.utc(2026, 12, 16, 9),
      ),
    );
    await repository.saveLocalProgress(
      userId: _user,
      progress: ReadingProgressDto(
        itemId: _item2,
        percentage: 55,
        isFinished: true,
        position: 'local2',
        lastReadAt: DateTime.utc(2026, 12, 16, 9),
        updatedAt: DateTime.utc(2026, 12, 16, 9),
      ),
    );
    api.serverProgress[_item2] = ReadingProgressDto(
      userId: _user,
      itemId: _item2,
      percentage: 50,
      position: 'server2',
      lastReadAt: DateTime.utc(2026, 12, 16, 10),
      updatedAt: DateTime.utc(2026, 12, 16, 10),
      revision: 2,
    );

    await repository.saveLocalBlob(
      userId: _user,
      blob: ClientDataBlobDto(
        itemId: _item1,
        data: <String, dynamic>{'a': 1},
        updatedAt: DateTime.utc(2026, 12, 16, 9),
        serverUpdatedAt: DateTime.utc(2026, 12, 16, 9),
      ),
    );
    await repository.saveLocalBlob(
      userId: _user,
      blob: ClientDataBlobDto(
        itemId: _item2,
        data: <String, dynamic>{'theme': 'dark', 'localOnly': true},
        updatedAt: DateTime.utc(2026, 12, 16, 9),
        serverUpdatedAt: DateTime.utc(2026, 12, 16, 9),
      ),
    );
    api.serverBlobs[_item2] = ClientDataBlobDto(
      userId: _user,
      itemId: _item2,
      data: <String, dynamic>{'theme': 'sepia', 'serverOnly': true},
      updatedAt: DateTime.utc(2026, 12, 16, 10),
      serverUpdatedAt: DateTime.utc(2026, 12, 16, 10),
      revision: 2,
    );

    final summary = await engine.syncPending(_user);

    expect(summary.conflicts, 2);
    expect(summary.pushedProgress, 2);
    expect(summary.pushedBlobs, 2);
    expect(api.calls, [
      'putProgressBatch:2',
      'putProgressBatch:1',
      'getAllProgress',
      'putBlobBatch:2',
      'putBlobBatch:1',
      'getFavorites',
    ]);
    expect(await repository.pendingCount(_user), 0);
    expect(api.serverProgress[_item1]!.percentage, 20);
    expect(api.serverProgress[_item2]!.percentage, 55);
    expect(api.serverProgress[_item2]!.position, 'local2');
    expect(api.serverProgress[_item2]!.isFinished, isTrue);
    expect((api.serverBlobs[_item2]!.data as Map)['localOnly'], isTrue);
    expect((api.serverBlobs[_item2]!.data as Map)['serverOnly'], isTrue);
    final local2 = await repository.getProgress(_user, _item2);
    expect(local2!.percentage, 55);
    expect(local2.isFinished, isTrue);
  });

  test('empty pending sync makes no API calls', () async {
    final summary = await engine.syncPending(_user);
    expect(api.calls, ['getAllProgress', 'getFavorites']);
    expect(summary.serverTime, now);
    expect(summary.pushedProgress, 0);
    expect(summary.pushedBlobs, 0);
  });

  test('syncPending seeds local favorites, pushes them and pulls remote ones',
      () async {
    await isar.writeTxn(() => isar.entrys.put(Entry(
          id: _item1,
          title: 'Local Favorite',
          description: '',
          imagePath: '',
          releaseDate: '',
          path: '',
          url: '',
          tags: const [],
          rating: 0,
          downloaded: true,
          isFavorited: true,
        )));
    await isar.writeTxn(() => isar.entrys.put(Entry(
          id: _item2,
          title: 'Remote Favorite',
          description: '',
          imagePath: '',
          releaseDate: '',
          path: '',
          url: '',
          tags: const [],
          rating: 0,
          downloaded: true,
          isFavorited: false,
        )));
    api.serverFavorites[_item2] = FavoriteDto(
      userId: _user,
      itemId: _item2,
      isFavorite: true,
      deviceId: 'other-device',
      updatedAt: DateTime.utc(2026, 12, 15, 9),
      serverUpdatedAt: DateTime.utc(2026, 12, 15, 9),
      revision: 3,
    );

    final summary = await engine.syncPending(_user);

    expect(summary.pushedFavorites, 1);
    expect(summary.pulledFavorites, 1);
    expect(api.serverFavorites[_item1]!.isFavorite, isTrue);
    expect(await repository.pendingCount(_user), 0);
    expect(api.calls, ['getAllProgress', 'putFavoriteBatch:1', 'getFavorites']);
    final local1 = await isar.entrys.where().idEqualTo(_item1).findFirst();
    final local2 = await isar.entrys.where().idEqualTo(_item2).findFirst();
    expect(local1!.isFavorited, isTrue);
    expect(local2!.isFavorited, isTrue);
  });

  test(
      'syncPending pulls progress started on another device for Continue Reading',
      () async {
    await isar.writeTxn(() => isar.entrys.put(Entry(
          id: _item1,
          title: 'Remote Book',
          description: '',
          imagePath: '',
          releaseDate: '',
          path: '',
          url: '',
          tags: const [],
          rating: 0,
          downloaded: false,
        )));
    api.serverProgress[_item1] = ReadingProgressDto(
      userId: _user,
      itemId: _item1,
      percentage: 37,
      position: 'remote-cfi',
      currentPage: 4,
      totalPages: 12,
      lastReadAt: DateTime.utc(2026, 12, 16, 9),
      updatedAt: DateTime.utc(2026, 12, 16, 9),
      revision: 2,
    );

    final summary = await engine.syncPending(_user);

    expect(summary.pulled, 1);
    expect(api.calls, ['getAllProgress', 'getFavorites']);
    final entry = await isar.entrys.where().idEqualTo(_item1).findFirst();
    expect(entry!.progress, 37);
    expect(entry.epubCfi, 'remote-cfi');
    expect(entry.pageNum, 4);
    expect(entry.downloaded, isFalse);
    final local = await repository.getProgress(_user, _item1);
    expect(local!.percentage, 37);
    expect(await repository.pendingCount(_user), 0);
  });

  test('syncBook pushes a dirty unfavorite and applies the server state',
      () async {
    await isar.writeTxn(() => isar.entrys.put(Entry(
          id: _item1,
          title: 'Book',
          description: '',
          imagePath: '',
          releaseDate: '',
          path: '',
          url: '',
          tags: const [],
          rating: 0,
          downloaded: true,
          isFavorited: false,
        )));
    await repository.saveLocalFavorite(
      userId: _user,
      favorite: FavoriteDto(
        itemId: _item1,
        isFavorite: false,
        updatedAt: DateTime.utc(2026, 12, 16, 11),
      ),
    );

    final summary = await engine.syncBook(userId: _user, itemId: _item1);

    expect(summary.pushedFavorites, 1);
    expect(api.serverFavorites[_item1]!.isFavorite, isFalse);
    expect(await repository.pendingCount(_user), 0);
    expect((await repository.getFavorite(_user, _item1))!.isFavorite, isFalse);
  });

  test('plugin unavailable propagates and keeps pending changes local',
      () async {
    await repository.saveLocalProgress(
      userId: _user,
      progress: ReadingProgressDto(
        itemId: _item1,
        percentage: 30,
        lastReadAt: now,
        updatedAt: now,
      ),
    );
    api.unavailable = true;

    await expectLater(
      engine.syncPending(_user),
      throwsA(isA<AnnotationApiException>().having(
        (e) => e.kind,
        'kind',
        AnnotationApiErrorKind.pluginUnavailable,
      )),
    );
    expect(await repository.pendingProgressCount(_user), 1);
    expect((await repository.getProgress(_user, _item1))!.percentage, 30);

    await expectLater(
      engine.syncBook(userId: _user, itemId: _item1),
      throwsA(isA<AnnotationApiException>()),
    );
    expect(await repository.pendingProgressCount(_user), 1);
  });
}
